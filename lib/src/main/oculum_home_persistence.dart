part of '../../main.dart';

// A Windows reader can briefly block replace/delete. Keep the same temporary
// file and the existing fallback. Never unlink the primary to force a rename.
Future<T> oculumRetrySaveFileLock<T>(
  Future<T> Function() operation, {
  bool? windows,
}) async {
  final retry = windows ?? (!kIsWeb && Platform.isWindows);
  for (var attempt = 0; ; attempt++) {
    try {
      return await operation();
    } on FileSystemException catch (error) {
      final code = error.osError?.errorCode;
      if (!retry || attempt >= 4 || (code != 5 && code != 32 && code != 33)) {
        rethrow;
      }
      await Future<void>.delayed(Duration(milliseconds: 25 << attempt));
    }
  }
}

/// Runtime lookups use one normalized key per element. Preserve the original
/// spelling, type and aliases until that specific element is edited. Attach
/// this metadata to the loaded map, never to a campaign or a network payload.
class _SavedResistanceMap {
  _SavedResistanceMap(this.raw, this.resolved, this.legacy);
  final Map<String, dynamic> raw;
  final Map<String, String> resolved;
  final Object? legacy;
  static final _sources = Expando<_SavedResistanceMap>();

  static void load(
    Map<String, String> target,
    Object? input, {
    String Function(String)? preset,
    Object? legacy,
  }) {
    final raw = input is Map
        ? Map<String, dynamic>.from(input)
        : <String, dynamic>{};
    target.clear();
    for (final entry in raw.entries) {
      if (entry.key.trim().isEmpty) continue;
      final id = oculumNormalizeElementId(entry.key);
      final text = '${entry.value}'.trim();
      if (preset == null && text.isEmpty) continue;
      // Same precedence as the Monster Book: exact ID, then first alias.
      if (entry.key == id || !target.containsKey(id)) {
        target[id] = preset?.call(text) ?? text;
      }
    }
    _sources[target] =
        mapEquals<String, dynamic>(raw, target) &&
            (legacy == null || legacy is String)
        ? null
        : _SavedResistanceMap(raw, Map.of(target), legacy);
  }

  static Object legacyValue(Map<String, String> values, String current) {
    final original = _sources[values]?.legacy;
    return original != null && '$original' == current ? original : current;
  }

  static Map<String, dynamic> encode(Map<String, String> values) {
    final source = _sources[values];
    if (source == null) return Map<String, String>.of(values);
    if (mapEquals(values, source.resolved)) return Map.of(source.raw);
    final output = <String, dynamic>{};
    for (final entry in source.raw.entries) {
      final id = oculumNormalizeElementId(entry.key);
      if (entry.key.trim().isEmpty || values[id] == source.resolved[id]) {
        output[entry.key] = entry.value;
      }
    }
    // A changed or deleted element must never revive an older saved alias.
    for (final entry in values.entries) {
      if (entry.value != source.resolved[entry.key]) {
        output[entry.key] = entry.value;
      }
    }
    return output;
  }
}

const _oculumAnymareapGrantField = 'soulFighterEliteAnymareapGranted';

Iterable<String> _oculumGeneratedMonsterIdentities(
  MonsterBookEntry monster, {
  bool includeDisplayNames = true,
}) => [
  monster.id,
  monster.speciesNameIt,
  monster.speciesNameEn,
  if (includeDisplayNames) ...[monster.nameIt, monster.nameEn],
].map(oculumNormalizeText).where((label) => label.isNotEmpty);

Iterable<String> _oculumGeneratedMonsterAliases(MonsterBookEntry monster) =>
    oculumMonsterNameSearchAliases(
      monster,
    ).map(oculumNormalizeText).where((label) => label.isNotEmpty);

({MonsterBookEntry? exact, List<MonsterBookEntry> suggestions})
oculumLookupMonsterId(
  String value, {
  Set<String> preferredElements = const {},
}) {
  final query = oculumNormalizeText(value);
  if (query.isEmpty) return (exact: null, suggestions: const []);
  final nameQuery = OculumNameQuery(query);
  final id = value.trim().toLowerCase();
  final direct = monsterById(id);
  if (direct?.visibleInMonsterBook == true) {
    return (exact: direct, suggestions: const []);
  }

  final exactMatches = <MonsterBookEntry>[];
  final candidates = <(MonsterBookEntry, Set<String>)>[];
  for (final entry in monsterBookEntries) {
    if (!entry.visibleInMonsterBook) continue;
    final labels = {
      ..._oculumGeneratedMonsterIdentities(entry),
      ..._oculumGeneratedMonsterAliases(entry),
    };
    if (labels.contains(query)) exactMatches.add(entry);
    candidates.add((entry, labels));
  }
  if (exactMatches.length == 1) {
    return (exact: exactMatches.single, suggestions: const []);
  }
  if (exactMatches.isNotEmpty) {
    final displayMatches = exactMatches
        .where(
          (entry) =>
              oculumNormalizeText(entry.nameIt) == query ||
              oculumNormalizeText(entry.nameEn) == query,
        )
        .toList(growable: false);
    if (displayMatches.length == 1) {
      return (exact: displayMatches.single, suggestions: const []);
    }
    // A renamed base can share its old species label with derived variants.
    // Preserve the approved ID-bound spoken alias while custom display names
    // above retain their existing priority and true ambiguity stays explicit.
    final historicalMatches = exactMatches
        .where(
          (entry) => oculumMonsterNameIsApprovedLegacyAlias(
            entry,
            query,
            normalize: oculumNormalizeText,
          ),
        )
        .toList(growable: false);
    if (displayMatches.isEmpty && historicalMatches.length == 1) {
      return (exact: historicalMatches.single, suggestions: const []);
    }
    final ambiguous = displayMatches.isEmpty ? exactMatches : displayMatches;
    return (exact: null, suggestions: ambiguous.take(6).toList());
  }

  final ranked = <(MonsterBookEntry, int)>[];
  for (final (entry, labels) in candidates) {
    final score = labels.fold(0, (best, label) {
      final literal = nameQuery.score(label);
      if (literal > 0) return max(best, literal);
      if (best > 500) return best;
      final fuzzy = min(500, oculumSearchScore(query, label));
      if (query.length < 4 || (query.length - label.length).abs() > 2) {
        return max(best, fuzzy);
      }
      final distance = oculumLevenshtein(query, label);
      return max(best, distance <= 2 ? max(fuzzy, 500 - 50 * distance) : fuzzy);
    });
    if (score >= 50) {
      ranked.add((
        entry,
        nameQuery.rank(
          score,
          preferredElement: preferredElements.contains(
            oculumNormalizeElementId(entry.elementId),
          ),
        ),
      ));
    }
  }
  ranked.sort((a, b) {
    final scoreOrder = b.$2.compareTo(a.$2);
    if (scoreOrder != 0) return scoreOrder;
    final nameOrder = a.$1.nameIt.compareTo(b.$1.nameIt);
    return nameOrder != 0 ? nameOrder : a.$1.id.compareTo(b.$1.id);
  });
  return (
    exact: null,
    suggestions: ranked
        .take(6)
        .map((match) => match.$1)
        .toList(growable: false),
  );
}

MonsterBookEntry? oculumMonsterBookEntryForGeneratedEntity(
  String description,
  String name,
) {
  final requestedName = oculumNormalizeText(name);
  final details = oculumNormalizeText(description);
  final text = '$requestedName $details'.trim();
  if (text.isEmpty) return null;
  final entries = monsterBookEntries;

  for (final value in [name, description]) {
    final source = value.trim().toLowerCase();
    if (source.isEmpty) continue;
    if (oculumIsRetiredMonsterId(source)) return null;
    final byId = entries.where((entry) => entry.id == source).firstOrNull;
    if (byId != null) return byId;
  }

  final exactDisplay = requestedName.isEmpty
      ? const <MonsterBookEntry>[]
      : entries
            .where(
              (entry) =>
                  oculumNormalizeText(entry.nameIt) == requestedName ||
                  oculumNormalizeText(entry.nameEn) == requestedName,
            )
            .toList(growable: false);
  final exactLegacy = exactDisplay.isNotEmpty
      ? exactDisplay
      : entries
            .where(
              (entry) => _oculumGeneratedMonsterIdentities(
                entry,
                includeDisplayNames: false,
              ).contains(requestedName),
            )
            .toList(growable: false);
  final exact = exactLegacy.isNotEmpty || requestedName.isEmpty
      ? exactLegacy
      : entries
            .where(
              (entry) =>
                  _oculumGeneratedMonsterAliases(entry).contains(requestedName),
            )
            .toList(growable: false);
  if (exact.length == 1) return exact.single;
  if (exact.isNotEmpty) {
    return exact
        .where(
          (entry) => _oculumGeneratedMonsterIdentities(
            entry,
            includeDisplayNames: false,
          ).any(details.contains),
        )
        .singleOrNull;
  }

  MonsterBookEntry? closest;
  var longest = 0;
  var ambiguous = false;
  final boundedText = ' $text ';
  for (final entry in entries) {
    final matches = {
      ..._oculumGeneratedMonsterIdentities(entry).where(text.contains),
      ..._oculumGeneratedMonsterAliases(
        entry,
      ).where((label) => boundedText.contains(' $label ')),
    };
    for (final label in matches) {
      if (label.length < longest) continue;
      if (label.length > longest) {
        closest = entry;
        longest = label.length;
        ambiguous = false;
      } else if (closest?.id != entry.id) {
        ambiguous = true;
      }
    }
  }
  return ambiguous ? null : closest;
}

Map<String, dynamic> _decodeOculumJsonMapInWorker(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is! Map) {
    throw const FormatException('Oculum save root is not a JSON object.');
  }
  return Map<String, dynamic>.from(decoded);
}

String _encodeOculumJsonMapInWorker(Map<String, dynamic> data) {
  return jsonEncode(data);
}

String _oculumRawSampleSignature(String raw) {
  if (raw.isEmpty) return '0';
  final length = raw.length;
  const sampleSize = 96;
  final start = raw.substring(0, min(sampleSize, length));
  final middleStart = max(0, (length ~/ 2) - (sampleSize ~/ 2));
  final middle = raw.substring(
    middleStart,
    min(length, middleStart + sampleSize),
  );
  final end = raw.substring(max(0, length - sampleSize));
  return '$length:${start.hashCode}:${middle.hashCode}:${end.hashCode}';
}

Map<String, dynamic> oculumPreparePortraitEditorPreview(
  Map<String, dynamic> input,
) {
  final rawBytes = input['bytes'];
  if (rawBytes is! Uint8List || rawBytes.isEmpty) {
    return <String, dynamic>{};
  }
  img.Image? decoded;
  try {
    decoded = img.decodeImage(rawBytes);
  } catch (_) {
    return <String, dynamic>{};
  }
  if (decoded == null || decoded.width <= 0 || decoded.height <= 0) {
    return <String, dynamic>{};
  }

  final requestedDimension = (input['maxDimension'] as num?)?.toInt() ?? 512;
  final maxDimension = requestedDimension.clamp(256, 768);
  img.Image preview = decoded;
  final largestSide = max(decoded.width, decoded.height);
  if (largestSide > maxDimension) {
    final scale = maxDimension / largestSide;
    preview = img.copyResize(
      decoded,
      width: max(1, (decoded.width * scale).round()),
      height: max(1, (decoded.height * scale).round()),
      interpolation: img.Interpolation.average,
    );
  }
  final encoded = preview.hasAlpha
      ? img.encodePng(preview)
      : img.encodeJpg(preview, quality: 86);
  if (encoded.isEmpty) return <String, dynamic>{};
  return <String, dynamic>{
    'bytes': Uint8List.fromList(encoded),
    'width': decoded.width,
    'height': decoded.height,
  };
}

Uint8List oculumRenderPortraitEditorCrop(Map<String, dynamic> input) {
  final rawBytes = input['bytes'];
  if (rawBytes is! Uint8List || rawBytes.isEmpty) return Uint8List(0);
  img.Image? decoded;
  try {
    decoded = img.decodeImage(rawBytes);
  } catch (_) {
    return Uint8List(0);
  }
  if (decoded == null || decoded.width <= 0 || decoded.height <= 0) {
    return Uint8List(0);
  }

  var working = decoded;
  final rotationDegrees = (input['rotationDegrees'] as num?)?.toInt() ?? 0;
  if (rotationDegrees % 360 != 0) {
    working = img.copyRotate(
      working,
      angle: rotationDegrees,
      interpolation: img.Interpolation.cubic,
    );
  }
  if (input['flipHorizontal'] == true) {
    working = img.flipHorizontal(working);
  }

  final contrast = (input['contrast'] as num?)?.toDouble() ?? 1.0;
  final saturation = (input['saturation'] as num?)?.toDouble() ?? 1.0;
  final brightness = (input['brightness'] as num?)?.toDouble() ?? 1.0;
  if (contrast != 1.0 || saturation != 1.0 || brightness != 1.0) {
    working = img.adjustColor(
      working,
      contrast: contrast,
      saturation: saturation,
      brightness: brightness,
    );
  }

  final zoom = ((input['zoom'] as num?)?.toDouble() ?? 1.0).clamp(1.0, 3.0);
  final offsetX = ((input['offsetX'] as num?)?.toDouble() ?? 0.0).clamp(
    -1.0,
    1.0,
  );
  final offsetY = ((input['offsetY'] as num?)?.toDouble() ?? 0.0).clamp(
    -1.0,
    1.0,
  );
  final minSide = min(working.width, working.height);
  final cropSide = (minSide / zoom).round().clamp(1, minSide);
  final maxX = max(0, working.width - cropSide);
  final maxY = max(0, working.height - cropSide);
  final cropX = ((offsetX + 1) * 0.5 * maxX).round().clamp(0, maxX);
  final cropY = ((offsetY + 1) * 0.5 * maxY).round().clamp(0, maxY);
  final cropped = img.copyCrop(
    working,
    x: cropX,
    y: cropY,
    width: cropSide,
    height: cropSide,
  );
  final requestedOutputSize = (input['outputSize'] as num?)?.toInt() ?? 0;
  final outputSize = requestedOutputSize > 0
      ? requestedOutputSize.clamp(1, 4096)
      : min(cropSide, 4096);
  final outputQuality = ((input['outputQuality'] as num?)?.toInt() ?? 96).clamp(
    72,
    96,
  );
  final resized = img.copyResize(
    cropped,
    width: outputSize,
    height: outputSize,
    interpolation: img.Interpolation.cubic,
  );
  final encoded = resized.hasAlpha
      ? img.encodePng(resized)
      : img.encodeJpg(resized, quality: outputQuality);
  return encoded.isEmpty ? Uint8List(0) : Uint8List.fromList(encoded);
}

// ignore_for_file: invalid_use_of_protected_member, unused_element

Map<String, String> _encodeOculumSavePayloadForStorage(
  Map<String, dynamic> data,
) {
  final encoded = jsonEncode(data);
  final comparable = Map<String, dynamic>.from(data)
    ..remove('savedAt')
    ..remove('saveRevision');
  final comparableEncoded = jsonEncode(comparable);
  return <String, String>{
    'encoded': encoded,
    'contentSignature':
        '${comparableEncoded.length}:${comparableEncoded.hashCode}',
  };
}

String _oculumSaveContentSignature(Map<String, dynamic> data) {
  final comparable = Map<String, dynamic>.from(data)
    ..remove('savedAt')
    ..remove('saveRevision');
  final encoded = jsonEncode(comparable);
  return '${encoded.length}:${encoded.hashCode}';
}

String _encodeOculumHistorySnapshot(Map<String, dynamic> sheet) {
  return jsonEncode(sheet);
}

Map<String, dynamic> _compareOculumSheetSnapshots(
  Map<String, dynamic> message,
) {
  final previous = Map<String, dynamic>.from(message['previous'] as Map);
  final next = Map<String, dynamic>.from(message['next'] as Map);
  final realtimeKeys = (message['realtimeKeys'] as List).cast<String>();
  final previousSnapshot = jsonEncode(previous);
  for (final key in realtimeKeys) {
    previous.remove(key);
    next.remove(key);
  }
  return <String, dynamic>{
    'changed': jsonEncode(previous) != jsonEncode(next),
    'previousSnapshot': previousSnapshot,
  };
}

// An explicit local restore starts a new journal lineage, even when every
// campaign ID, sheet tag and revision in the imported backup is unchanged.
const _progressGenerationKey = 'progressJournalGeneration';
const _emptyAfterDeletionKey = 'emptyAfterCampaignDeletion';

@visibleForTesting
Map<String, dynamic> oculumCloudSaveForAccount(
  Map<String, dynamic> savePayload,
  String accountId,
) {
  final journal = savePayload['personalMarketPending'];
  final marketJournal = journal is Map ? journal : const {};
  final ownJournal = <String, dynamic>{
    for (final entry in marketJournal.entries)
      if (entry.key is String &&
          entry.value is Map &&
          entry.value['requesterUserId'] == accountId &&
          entry.value['privateMaster'] != true)
        entry.key as String: entry.value,
  };
  final filtered =
      savePayload.containsKey('privateMasterMarkets') ||
          savePayload.containsKey(_progressGenerationKey) ||
          savePayload.containsKey(_emptyAfterDeletionKey) ||
          ownJournal.length != marketJournal.length
      ? (Map<String, dynamic>.of(savePayload)
          ..remove(_progressGenerationKey)
          ..remove(_emptyAfterDeletionKey)
          ..remove('privateMasterMarkets')
          ..['personalMarketPending'] = ownJournal)
      : savePayload;
  return oculumSessionMaterialCloudSaveForMaster(filtered, accountId);
}

extension _OculumHomePersistence on _OculumHomePageState {
  static String get _progressJournalPreferenceKey =>
      oculumProfiledStorageKey('oculum_progress_journal_v1');
  // If a recovery copy cannot be verified, keep the old journal intact.
  // Normal full saves remain available.
  static final _protectProgressJournal = Expando<bool>();
  static const List<String> _experienceProgressKeys = <String>[
    'exp',
    'livello',
    'grado',
    'expMilestoneRegenClaimed',
    'expHundredRegenRemainder',
    'levelUpDaAssegnare',
    'monsterStatPoints',
    'skillActivationSpentResources',
    'currentResilienza',
    'currentVolonta',
    'currentMateria',
    'currentHp',
    'hpTemp',
    'hpTempBonusConsumati',
    'scudoOculum',
    'currentOculum',
    'normalCurrentOculum',
    'temporaryOculum',
    'temporaryOculumRollsRemaining',
    'raccoltaResilienzaSpesa',
    'raccoltaVolontaSpesa',
    'raccoltaMateriaSpesa',
    'raccoltaOculumSpesa',
    'presaMaterialiGrammi',
    'presaMaterialiSpesiGrammi',
    'presaMaterialiLivelli',
    'presaMaterialiBonusTemporaneoGrammi',
  ];

  Future<File> _progressJournalFile() async {
    final directory = oculumPerformanceHarness
        ? await getTemporaryDirectory()
        : await getApplicationSupportDirectory();
    final suffix = oculumPerformanceHarness
        ? '_profile_$pid'
        : oculumProfileFileSuffix;
    return File(
      '${directory.path}${Platform.pathSeparator}'
      'oculum_progress_journal_v1$suffix.json',
    );
  }

  Future<String?> _readProgressJournalRaw() async {
    oculumProgressProfileCount('journalDiskReads');
    if (kIsWeb) {
      final prefs = await _prefs();
      return prefs.getString(_progressJournalPreferenceKey);
    }
    final file = await _progressJournalFile();
    if (!await file.exists()) return null;
    return file.readAsString();
  }

  Future<void> _writeProgressJournalRaw(String raw) async {
    oculumProgressProfileCount('journalDiskWrites');
    if (kIsWeb) {
      final prefs = await _prefs();
      if (!await prefs.setString(_progressJournalPreferenceKey, raw)) {
        throw StateError('Progress journal write not verified');
      }
      return;
    }
    final file = await _progressJournalFile();
    if (!await _writeFileAtomically(file, raw)) {
      throw const FileSystemException('Progress journal write not verified');
    }
  }

  Future<void> _deleteProgressJournalRaw() async {
    if (kIsWeb) {
      final prefs = await _prefs();
      await prefs.remove(_progressJournalPreferenceKey);
      return;
    }
    final file = await _progressJournalFile();
    if (await file.exists()) await file.delete();
  }

  // Unresolved records never participate in a later automatic replay.
  // Three local slots per profile, 1 MiB each. Preserve the journal itself
  // if the slots are full or the platform refuses to save a copy.
  Future<bool> _archiveUnresolvedProgress(String raw) async {
    const limit = 1024 * 1024;
    if (raw.length > limit || utf8.encode(raw).length > limit) return false;
    for (var i = 1; i <= 3; i++) {
      if (kIsWeb) {
        final prefs = await _prefs();
        final key = '${_progressJournalPreferenceKey}_unresolved_$i';
        if (prefs.containsKey(key)) {
          if (prefs.getString(key) == raw) return true;
          continue;
        }
        return await prefs.setString(key, raw) && prefs.getString(key) == raw;
      }
      final current = await _progressJournalFile();
      final copy = File('${current.path}.unresolved.$i');
      if (await copy.exists()) {
        if (await copy.length() <= limit && await copy.readAsString() == raw) {
          return true;
        }
        continue;
      }
      await copy.create(exclusive: true);
      await copy.writeAsString(raw, flush: true);
      return await copy.readAsString() == raw;
    }
    return false;
  }

  String _progressKey(String campaign, String tag) =>
      jsonEncode([campaign, tag]);

  Map<String, dynamic> _progressJournalSheet(String tag) {
    final key = _progressKey(activeCampaignId, tag);
    return progressJournalSheets.putIfAbsent(key, () {
          // Old stores only receive their first campaign ID after replay.
          return progressJournalSheets.remove(_progressKey('', tag)) ??
              <String, dynamic>{};
        })
        as Map<String, dynamic>;
  }

  // All three patches hold absolute balances. A later write supersedes only
  // the fields it actually contains, without applying a payment a second time.
  void _recordProgressBalances(
    String tag,
    String kind,
    Map<String, dynamic> values,
  ) {
    final patch = _progressJournalSheet(tag);
    for (final other in const ['experience', 'vitals', 'currentOculum']) {
      if (other == kind) continue;
      final previous = patch[other];
      if (previous is Map) {
        patch[other] = Map<String, dynamic>.from(previous)
          ..removeWhere((key, _) => values.containsKey(key));
      }
    }
    patch[kind] = values;
  }

  void _scheduleProgressJournalWrite({bool immediate = false}) {
    progressJournalRevision++;
    progressJournalSaveTimer?.cancel();
    progressJournalSaveTimer = Timer(
      immediate
          ? const Duration(milliseconds: 120)
          : const Duration(milliseconds: 320),
      _queueProgressJournalWrite,
    );
  }

  void _queueProgressJournalWrite() {
    progressJournalSaveTimer?.cancel();
    progressJournalSaveTimer = null;
    if (_protectProgressJournal[this] == true || progressJournalSheets.isEmpty) {
      return;
    }
    // Freeze only the small journal before awaiting a previous disk write.
    final payload = <String, dynamic>{
      'version': 2,
      'saveRevision': salvataggioRevisione,
      'generation': extraTopLevelSaveFields[_progressGenerationKey] ?? '',
      'sheets': oculumCopyJsonTree(progressJournalSheets),
    };
    progressJournalWriteChain = progressJournalWriteChain
        .catchError((Object _, StackTrace _) {})
        .then((_) async {
          var raw = '';
          if (kIsWeb) {
            raw = jsonEncode(payload);
          } else {
            try {
              raw = await compute(
                _encodeOculumJsonMapInWorker,
                payload,
                debugLabel: 'oculum-progress-journal-encode',
              );
            } catch (_) {
              raw = jsonEncode(payload);
            }
          }
          if (_protectProgressJournal[this] != true) {
            await _writeProgressJournalRaw(raw);
          }
        })
        .catchError((Object error, StackTrace _) {
          // A failed journal write must never stop the normal full save.
          debugPrint(
            'Oculum progress journal write failed: ${error.runtimeType}',
          );
        });
  }

  void recordArtIntegrityProgress(
    Iterable<int> artIndexes, {
    bool immediate = false,
  }) {
    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      return;
    }
    final tag = sheetTagAt(schedaCorrente);
    final sheetPatch = _progressJournalSheet(tag);
    final existingArts = sheetPatch['arts'];
    final artPatch = existingArts is Map
        ? Map<String, dynamic>.from(existingArts)
        : <String, dynamic>{};
    final existingExhaustion = sheetPatch['artExhaustion'];
    final exhaustionPatch = existingExhaustion is Map
        ? Map<String, dynamic>.from(existingExhaustion)
        : <String, dynamic>{};
    final existingCorePower = sheetPatch['artCorePower'];
    final corePowerPatch = existingCorePower is Map
        ? Map<String, dynamic>.from(existingCorePower)
        : <String, dynamic>{};
    var changed = false;
    for (final index in artIndexes) {
      if (index < 0 || index >= arti.length) continue;
      artPatch['$index'] = arti[index].integritaCorrente;
      exhaustionPatch['$index'] = arti[index].esaurimentoCompleto;
      corePowerPatch['$index'] = arti[index].bonusIntegritaNucleoTemporaneo;
      changed = true;
    }
    if (!changed) return;
    sheetPatch['arts'] = artPatch;
    sheetPatch['artExhaustion'] = exhaustionPatch;
    sheetPatch['artCorePower'] = corePowerPatch;
    _scheduleProgressJournalWrite(immediate: immediate);
  }

  void recordAggiustaNucleoProgress({bool immediate = false}) {
    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      return;
    }
    schedePersonaggio[schedaCorrente]['aggiustaNucleoUsato'] =
        aggiustaNucleoUsato;
    final tag = sheetTagAt(schedaCorrente);
    _progressJournalSheet(tag)['aggiustaNucleoUsato'] = aggiustaNucleoUsato;
    _scheduleProgressJournalWrite(immediate: immediate);
  }

  void recordArtSkillLevelProgress(
    int artIndex,
    int skillIndex, {
    bool immediate = false,
  }) {
    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      return;
    }
    if (artIndex < 0 || artIndex >= arti.length) return;
    if (skillIndex < 0 || skillIndex >= arti[artIndex].skills.length) return;

    final tag = sheetTagAt(schedaCorrente);
    final sheetPatch = _progressJournalSheet(tag);
    final existingArts = sheetPatch['artSkillLevels'];
    final artSkillPatch = existingArts is Map
        ? Map<String, dynamic>.from(existingArts)
        : <String, dynamic>{};
    final existingSkills = artSkillPatch['$artIndex'];
    final skillPatch = existingSkills is Map
        ? Map<String, dynamic>.from(existingSkills)
        : <String, dynamic>{};
    skillPatch['$skillIndex'] = arti[artIndex].skills[skillIndex].livello;
    artSkillPatch['$artIndex'] = skillPatch;
    sheetPatch['artSkillLevels'] = artSkillPatch;
    final existingTimers = sheetPatch['artSkillActiveTurns'];
    final timerArts = existingTimers is Map
        ? Map<String, dynamic>.from(existingTimers)
        : <String, dynamic>{};
    final oldTimerSkills = timerArts['$artIndex'];
    final timerSkills = oldTimerSkills is Map
        ? Map<String, dynamic>.from(oldTimerSkills)
        : <String, dynamic>{};
    timerSkills['$skillIndex'] =
        arti[artIndex].skills[skillIndex].activeTurnsRemaining;
    timerArts['$artIndex'] = timerSkills;
    sheetPatch['artSkillActiveTurns'] = timerArts;
    _scheduleProgressJournalWrite(immediate: immediate);
  }

  void recordArtSkillOculumProgress(
    int artIndex,
    int skillIndex, {
    bool immediate = false,
  }) {
    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      return;
    }
    if (artIndex < 0 || artIndex >= arti.length) return;
    if (skillIndex < 0 || skillIndex >= arti[artIndex].skills.length) return;
    final skill = arti[artIndex].skills[skillIndex];
    final values = <String, dynamic>{
      'oculumMinimiPerLivello': List<int>.from(skill.oculumMinimiPerLivello),
      'oculumMassimiPerLivello': List<int>.from(skill.oculumMassimiPerLivello),
      'oculumMassimiInizialiPerLivello': List<int>.from(
        skill.oculumMassimiInizialiPerLivello,
      ),
      'oculumLimitiManualiPerLivello': List<bool>.from(
        skill.oculumLimitiManualiPerLivello,
      ),
      'aumentoMassimoOculumAttivoPerLivello': List<bool>.from(
        skill.aumentoMassimoOculumAttivoPerLivello,
      ),
      'costoOculumDisabilitatoPerLivello': List<bool>.from(
        skill.costoOculumDisabilitatoPerLivello,
      ),
      'risorseCostoPerLivello': List<String>.from(skill.risorseCostoPerLivello),
    };
    final sheetArts = schedePersonaggio[schedaCorrente]['arti'];
    if (sheetArts is List && artIndex < sheetArts.length) {
      final sheetArt = sheetArts[artIndex];
      if (sheetArt is Map && sheetArt['skills'] is List) {
        final sheetSkills = sheetArt['skills'] as List;
        if (skillIndex < sheetSkills.length && sheetSkills[skillIndex] is Map) {
          (sheetSkills[skillIndex] as Map).addAll(values);
        }
      }
    }
    final tag = sheetTagAt(schedaCorrente);
    final sheetPatch = _progressJournalSheet(tag);
    final existingArts = sheetPatch['artSkillOculum'];
    final artPatch = existingArts is Map
        ? Map<String, dynamic>.from(existingArts)
        : <String, dynamic>{};
    final existingSkills = artPatch['$artIndex'];
    final skillPatch = existingSkills is Map
        ? Map<String, dynamic>.from(existingSkills)
        : <String, dynamic>{};
    skillPatch['$skillIndex'] = values;
    artPatch['$artIndex'] = skillPatch;
    sheetPatch['artSkillOculum'] = artPatch;
    _scheduleProgressJournalWrite(immediate: immediate);
  }

  void recordRuneArtProgress(int artIndex, {bool immediate = false}) {
    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      return;
    }
    if (artIndex < 0 || artIndex >= arti.length) return;
    final art = arti[artIndex];
    final values = <String, dynamic>{
      'runeWordsKnown': List<String>.from(art.runeWordsKnown),
      'runeQuickWordIds': List<String>.from(art.runeQuickWordIds),
      'runeQuickWordIdsSlot2': List<String>.from(art.runeQuickWordIdsSlot2),
      'runeActiveSlot': art.runeActiveSlot,
      'runeCustomWords': art.runeCustomWords
          .map((word) => word.toJson())
          .toList(),
      'runeBooksRead': art.runeBooksRead,
    };
    final sheetArts = schedePersonaggio[schedaCorrente]['arti'];
    if (sheetArts is List && artIndex < sheetArts.length) {
      final sheetArt = sheetArts[artIndex];
      if (sheetArt is Map) sheetArt.addAll(values);
    }
    final tag = sheetTagAt(schedaCorrente);
    final sheetPatch = _progressJournalSheet(tag);
    final existingRuneArts = sheetPatch['runeArts'];
    final runeArtsPatch = existingRuneArts is Map
        ? Map<String, dynamic>.from(existingRuneArts)
        : <String, dynamic>{};
    runeArtsPatch['$artIndex'] = values;
    sheetPatch['runeArts'] = runeArtsPatch;
    _scheduleProgressJournalWrite(immediate: immediate);
  }

  void recordExperienceProgress({bool immediate = false}) {
    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      return;
    }
    final values = <String, dynamic>{
      'exp': expController.text,
      'livello': livelloController.text,
      'grado': gradoController.text,
      'expMilestoneRegenClaimed': expMilestoneRegenClaimed,
      'expHundredRegenRemainder': expHundredRegenRemainder,
      'levelUpDaAssegnare': levelUpDaAssegnare,
      'monsterStatPoints': monsterStatPoints,
      'currentResilienza': currentResilienzaController.text,
      'currentVolonta': currentVolontaController.text,
      'currentMateria': currentMateriaController.text,
      'currentHp': currentHpController.text,
      'hpTemp': hpTempController.text,
      'hpTempBonusConsumati': hpTempBonusConsumati,
      'scudoOculum': scudoOculumController.text,
      'currentOculum': currentOculum().toString(),
      'normalCurrentOculum': normalCurrentOculum(),
      'temporaryOculum': temporaryOculum,
      'temporaryOculumRollsRemaining': temporaryOculumRollsRemaining,
      'raccoltaResilienzaSpesa': raccoltaResilienzaSpesa,
      'raccoltaVolontaSpesa': raccoltaVolontaSpesa,
      'raccoltaMateriaSpesa': raccoltaMateriaSpesa,
      'raccoltaOculumSpesa': raccoltaOculumSpesa,
      'presaMaterialiGrammi': presaMaterialiGrammi,
      'presaMaterialiSpesiGrammi': _presaMaterialiSpesiGrammi,
      if (_presaMaterialiLivelli.isNotEmpty)
        'presaMaterialiLivelli': _presaMaterialiLivelli,
      'presaMaterialiBonusTemporaneoGrammi':
          presaMaterialiBonusTemporaneoGrammi,
      if (skillActivationSpentResources.isNotEmpty)
        'skillActivationSpentResources': skillActivationSpentResources.map(
          (key, value) => MapEntry(key, Map<String, num>.from(value)),
        ),
    };
    final currentSheet = schedePersonaggio[schedaCorrente];
    currentSheet.addAll(values);
    final tag = sheetTagAt(schedaCorrente);
    _recordProgressBalances(tag, 'experience', values);
    _scheduleProgressJournalWrite(immediate: immediate);
  }

  void recordRollDifficultyProgress({bool immediate = false}) {
    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      return;
    }
    final value = difficoltaTiroController.text;
    schedePersonaggio[schedaCorrente]['difficoltaTiro'] = value;
    final tag = sheetTagAt(schedaCorrente);
    _progressJournalSheet(tag)['rollDifficulty'] = value;
    _scheduleProgressJournalWrite(immediate: immediate);
  }

  void recordCurrentOculumProgress({bool immediate = false}) {
    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      return;
    }
    final values = <String, dynamic>{
      'currentOculum': currentOculumController.text,
      'normalCurrentOculum': normalCurrentOculum(),
      'temporaryOculum': temporaryOculum,
      'temporaryOculumRollsRemaining': temporaryOculumRollsRemaining,
      'raccoltaOculumSpesa': raccoltaOculumSpesa,
    };
    schedePersonaggio[schedaCorrente].addAll(values);
    final tag = sheetTagAt(schedaCorrente);
    _recordProgressBalances(tag, 'currentOculum', values);
    _scheduleProgressJournalWrite(immediate: immediate);
  }

  /// Small, recoverable patch for frequent combat/resource interactions.
  ///
  /// The complete save is still queued for cloud sync, backups and legacy
  /// compatibility. This journal write is deliberately tiny, so a burst of
  /// HP/shield buttons does not have to serialize every inventory, Art and
  /// diary before the next full checkpoint is ready.
  void recordCurrentVitalsProgress({bool immediate = false}) {
    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      return;
    }
    final previousHp = readIntValue(
      schedePersonaggio[schedaCorrente]['currentHp'],
      fallback: max(0, hpCorrenti()),
    );
    final values = <String, dynamic>{
      'currentHp': currentHpController.text,
      'hpTemp': hpTempController.text,
      'hpTempBonusConsumati': hpTempBonusConsumati,
      'scudo': scudoController.text,
      'scudoBonusConsumati': scudoBonusConsumati,
      'derivedNormalShieldBonus': _normalShieldBonus,
      'scudoCritico': '$_personalCriticalShields',
      'scudoOculum': scudoOculumController.text,
      'currentResilienza': currentResilienzaController.text,
      'currentVolonta': currentVolontaController.text,
      'currentMateria': currentMateriaController.text,
      'currentOculum': currentOculumController.text,
      'normalCurrentOculum': normalCurrentOculum(),
      'temporaryOculum': temporaryOculum,
      'temporaryOculumRollsRemaining': temporaryOculumRollsRemaining,
    };
    schedePersonaggio[schedaCorrente].addAll(values);
    registraPerditaVitaMantenimentoOcchiCaduti(
      ownerSheetId: sheetTagAt(schedaCorrente),
      previousHp: previousHp,
      currentHp: readIntValue(values['currentHp']),
    );
    _recordProgressBalances(sheetTagAt(schedaCorrente), 'vitals', values);
    _scheduleProgressJournalWrite(immediate: immediate);
  }

  void recordSkillFormOculumProgress(
    int skillIndex,
    int formIndex, {
    bool immediate = false,
  }) {
    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      return;
    }
    if (skillIndex < 0 || skillIndex >= skills.length) return;
    final skill = skills[skillIndex]..ensureForms();
    if (formIndex < 0 || formIndex >= skill.forme.length) return;
    final form = skill.forme[formIndex];
    final values = <String, dynamic>{
      'oculumMinimoUtilizzabile': form.oculumMinimoUtilizzabile,
      'oculumMassimoUtilizzabile': form.oculumMassimoUtilizzabile,
      'oculumMassimoMaestriaIniziale': form.oculumMassimoMaestriaIniziale,
      'oculumLimitiConfiguratiManualmente':
          form.oculumLimitiConfiguratiManualmente,
    };
    final sheetSkills = schedePersonaggio[schedaCorrente]['skills'];
    if (sheetSkills is List && skillIndex < sheetSkills.length) {
      final sheetSkill = sheetSkills[skillIndex];
      if (sheetSkill is Map && sheetSkill['forme'] is List) {
        final forms = sheetSkill['forme'] as List;
        if (formIndex < forms.length && forms[formIndex] is Map) {
          (forms[formIndex] as Map).addAll(values);
        }
      }
    }
    final tag = sheetTagAt(schedaCorrente);
    final sheetPatch = _progressJournalSheet(tag);
    final existingSkills = sheetPatch['skillForms'];
    final skillFormsPatch = existingSkills is Map
        ? Map<String, dynamic>.from(existingSkills)
        : <String, dynamic>{};
    final existingForms = skillFormsPatch['$skillIndex'];
    final formsPatch = existingForms is Map
        ? Map<String, dynamic>.from(existingForms)
        : <String, dynamic>{};
    formsPatch['$formIndex'] = values;
    skillFormsPatch['$skillIndex'] = formsPatch;
    sheetPatch['skillForms'] = skillFormsPatch;
    _scheduleProgressJournalWrite(immediate: immediate);
  }

  void _applyProgressPatchToSheet(
    Map<dynamic, dynamic> sheet,
    Map<String, dynamic> patch,
  ) {
    final experience = patch['experience'];
    if (experience is Map) {
      for (final key in _experienceProgressKeys) {
        if (experience.containsKey(key)) sheet[key] = experience[key];
      }
    }
    if (patch.containsKey('rollDifficulty')) {
      sheet['difficoltaTiro'] = '${patch['rollDifficulty']}';
    }
    if (patch.containsKey('aggiustaNucleoUsato')) {
      sheet['aggiustaNucleoUsato'] = readBoolValue(
        patch['aggiustaNucleoUsato'],
      );
    }
    final currentOculum = patch['currentOculum'];
    if (currentOculum is Map) {
      if (currentOculum.containsKey('currentOculum')) {
        sheet['currentOculum'] = '${currentOculum['currentOculum']}';
      }
      for (final key in const [
        'normalCurrentOculum',
        'temporaryOculum',
        'temporaryOculumRollsRemaining',
      ]) {
        if (currentOculum.containsKey(key)) sheet[key] = currentOculum[key];
      }
      if (currentOculum.containsKey('raccoltaOculumSpesa')) {
        sheet['raccoltaOculumSpesa'] = readIntValue(
          currentOculum['raccoltaOculumSpesa'],
        );
      }
    }
    final vitals = patch['vitals'];
    if (vitals is Map) {
      for (final key in const <String>[
        'currentHp',
        'hpTemp',
        'hpTempBonusConsumati',
        'scudo',
        'scudoBonusConsumati',
        'derivedNormalShieldBonus',
        'scudoCritico',
        'scudoOculum',
        'currentResilienza',
        'currentVolonta',
        'currentMateria',
        'currentOculum',
        'normalCurrentOculum',
        'temporaryOculum',
        'temporaryOculumRollsRemaining',
      ]) {
        if (vitals.containsKey(key)) sheet[key] = vitals[key];
      }
      oculumClampSheetCriticalShields(sheet);
    }
    final sheetSkills = sheet['skills'];
    final skillForms = patch['skillForms'];
    if (sheetSkills is List && skillForms is Map) {
      for (final skillEntry in skillForms.entries) {
        final skillIndex = int.tryParse('${skillEntry.key}');
        if (skillIndex == null ||
            skillIndex < 0 ||
            skillIndex >= sheetSkills.length ||
            skillEntry.value is! Map) {
          continue;
        }
        final sheetSkill = sheetSkills[skillIndex];
        if (sheetSkill is! Map || sheetSkill['forme'] is! List) continue;
        final forms = sheetSkill['forme'] as List;
        for (final formEntry in (skillEntry.value as Map).entries) {
          final formIndex = int.tryParse('${formEntry.key}');
          if (formIndex == null ||
              formIndex < 0 ||
              formIndex >= forms.length ||
              formEntry.value is! Map ||
              forms[formIndex] is! Map) {
            continue;
          }
          (forms[formIndex] as Map).addAll(formEntry.value as Map);
        }
      }
    }
    final sheetArts = sheet['arti'];
    if (sheetArts is! List) return;

    final arts = patch['arts'];
    if (arts is Map) {
      for (final entry in arts.entries) {
        final index = int.tryParse('${entry.key}');
        if (index == null || index < 0 || index >= sheetArts.length) continue;
        final art = sheetArts[index];
        if (art is Map) art['integritaCorrente'] = readIntValue(entry.value);
      }
    }

    final artExhaustion = patch['artExhaustion'];
    if (artExhaustion is Map) {
      for (final entry in artExhaustion.entries) {
        final index = int.tryParse('${entry.key}');
        if (index == null || index < 0 || index >= sheetArts.length) continue;
        final art = sheetArts[index];
        if (art is Map) {
          art['esaurimentoCompleto'] = readBoolValue(entry.value);
        }
      }
    }

    final artCorePower = patch['artCorePower'];
    if (artCorePower is Map) {
      for (final entry in artCorePower.entries) {
        final index = int.tryParse('${entry.key}');
        if (index == null || index < 0 || index >= sheetArts.length) continue;
        final art = sheetArts[index];
        if (art is Map) {
          art['bonusIntegritaNucleoTemporaneo'] = readIntValue(entry.value);
        }
      }
    }

    final runeArts = patch['runeArts'];
    if (runeArts is Map) {
      for (final entry in runeArts.entries) {
        final index = int.tryParse('${entry.key}');
        if (index == null ||
            index < 0 ||
            index >= sheetArts.length ||
            entry.value is! Map) {
          continue;
        }
        final art = sheetArts[index];
        if (art is Map) art.addAll(entry.value as Map);
      }
    }

    final artSkillOculum = patch['artSkillOculum'];
    if (artSkillOculum is Map) {
      for (final artEntry in artSkillOculum.entries) {
        final artIndex = int.tryParse('${artEntry.key}');
        if (artIndex == null ||
            artIndex < 0 ||
            artIndex >= sheetArts.length ||
            artEntry.value is! Map) {
          continue;
        }
        final art = sheetArts[artIndex];
        if (art is! Map || art['skills'] is! List) continue;
        final skills = art['skills'] as List;
        for (final skillEntry in (artEntry.value as Map).entries) {
          final skillIndex = int.tryParse('${skillEntry.key}');
          if (skillIndex == null ||
              skillIndex < 0 ||
              skillIndex >= skills.length ||
              skillEntry.value is! Map ||
              skills[skillIndex] is! Map) {
            continue;
          }
          (skills[skillIndex] as Map).addAll(skillEntry.value as Map);
        }
      }
    }

    final artSkillLevels = patch['artSkillLevels'];
    if (artSkillLevels is! Map) return;
    for (final artEntry in artSkillLevels.entries) {
      final artIndex = int.tryParse('${artEntry.key}');
      if (artIndex == null ||
          artIndex < 0 ||
          artIndex >= sheetArts.length ||
          artEntry.value is! Map) {
        continue;
      }
      final art = sheetArts[artIndex];
      if (art is! Map || art['skills'] is! List) continue;
      final skills = art['skills'] as List;
      for (final skillEntry in (artEntry.value as Map).entries) {
        final skillIndex = int.tryParse('${skillEntry.key}');
        if (skillIndex == null ||
            skillIndex < 0 ||
            skillIndex >= skills.length) {
          continue;
        }
        final skill = skills[skillIndex];
        if (skill is Map) {
          skill['livello'] = readIntValue(skillEntry.value);
          final timerArts = patch['artSkillActiveTurns'];
          final timerSkills = timerArts is Map ? timerArts['$artIndex'] : null;
          if (timerSkills is Map && timerSkills.containsKey('$skillIndex')) {
            skill['activeTurnsRemaining'] = max(
              0,
              readIntValue(timerSkills['$skillIndex']),
            );
          } else if (readIntValue(skillEntry.value) == 0) {
            skill['activeTurnsRemaining'] = 0;
          }
        }
      }
    }
  }

  // Null marks a duplicate inside the same campaign. Do not silently pick
  // a sheet when an old or edited store has ambiguous identifiers.
  Map<String, Map?> _journalTargets(Object? sheets) {
    final result = <String, Map?>{};
    if (sheets is! List) return result;
    for (final sheet in sheets.whereType<Map>()) {
      final tag = '${sheet['sheetTag'] ?? sheet['id'] ?? ''}';
      if (tag.isEmpty || tag == '---') continue;
      result[tag] = result.containsKey(tag) ? null : sheet;
    }
    return result;
  }

  Map<String, dynamic> _replayProgress(
    Map<String, dynamic> save,
    Map patches, {
    required bool legacy,
  }) {
    final campaigns = save['campaigns'];
    final root = _journalTargets(
      save['schedePersonaggio'] ?? (campaigns == null ? [save] : null),
    );
    final records = campaigns is List
        ? campaigns.whereType<Map>()
        : const <Map>[];
    final owners = <String, Map<String, Map?>>{};
    final active = '${save['activeCampaignId'] ?? ''}';
    for (final campaign in records) {
      final id = '${campaign['id'] ?? ''}';
      for (final sheet in _journalTargets(
        campaign['schedePersonaggio'],
      ).entries) {
        final index = owners[sheet.key] ??= {};
        index[id] = index.containsKey(id) ? null : sheet.value;
      }
    }

    final unresolved = Map<String, dynamic>.from(patches);
    for (final entry in patches.entries) {
      if (entry.value is! Map) continue;
      String id = '', tag = entry.key as String;
      if (!legacy) {
        Object? pair;
        try {
          pair = jsonDecode(tag);
        } on FormatException {
          continue;
        }
        if (pair is! List ||
            pair.length != 2 ||
            pair[0] is! String ||
            pair[1] is! String) {
          continue;
        }
        id = pair[0] as String;
        tag = pair[1] as String;
      }
      final matches = owners[tag];
      final mirror = root[tag];
      if (records.isEmpty) {
        // Old multi-sheet saves have no campaign container or persistent ID.
        if (mirror == null || (!legacy && active.isNotEmpty && active != id)) {
          continue;
        }
        if (legacy) id = active;
      } else {
        if (matches == null) continue;
        if (legacy) {
          if (matches.length == 1) {
            id = matches.keys.single;
            if (mirror != null && active.isNotEmpty && active != id) continue;
          } else if (active.isNotEmpty && mirror != null) {
            id = active;
          }
        }
        if (id.isEmpty || matches[id] == null) continue;
      }
      final patch = Map<String, dynamic>.from(entry.value as Map);
      final destination = matches?[id];
      if (destination != null) _applyProgressPatchToSheet(destination, patch);
      if (mirror != null &&
          (records.isEmpty ||
              active == id ||
              (active.isEmpty && records.length == 1))) {
        _applyProgressPatchToSheet(mirror, patch);
      }
      progressJournalSheets[_progressKey(id, tag)] = patch;
      unresolved.remove(entry.key);
    }
    return unresolved;
  }

  Future<void> _applyProgressJournal(
    Map<String, dynamic> saveData, {
    required Future<String?> rawFuture,
  }) async {
    progressJournalSheets.clear();
    _protectProgressJournal[this] = true;
    try {
      final raw = await rawFuture;
      if (raw == null || raw.trim().isEmpty) {
        _protectProgressJournal[this] = null;
        return;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['sheets'] is! Map) return;
      final version = readIntValue(decoded['version']);
      if (version != 1 && version != 2) return;
      final generation = saveData[_progressGenerationKey] ?? '';
      final belongs = version == 1
          ? generation == ''
          : decoded['generation'] == generation &&
                decoded['saveRevision'] ==
                    readIntValue(saveData['saveRevision']);
      final unresolved = belongs
          ? _replayProgress(
              saveData,
              decoded['sheets'] as Map,
              legacy: version == 1,
            )
          : decoded['sheets'] as Map;
      if (unresolved.isNotEmpty &&
          !await _archiveUnresolvedProgress(
            belongs ? jsonEncode({...decoded, 'sheets': unresolved}) : raw,
          )) {
        return;
      }
      _protectProgressJournal[this] = null;
    } catch (error) {
      if (kDebugMode || kProfileMode) {
        debugPrint('Oculum progress journal preserved: ${error.runtimeType}');
      }
    }
  }

  Future<void> _clearProgressJournalIfCurrent(int revision) async {
    if (revision != progressJournalRevision) {
      // A newer edit arrived during the full save. Bind it to the verified
      // checkpoint; otherwise the next startup would reject its old revision.
      _queueProgressJournalWrite();
      await progressJournalWriteChain;
      return;
    }
    progressJournalSaveTimer?.cancel();
    progressJournalSaveTimer = null;
    progressJournalSheets.clear();
    if (_protectProgressJournal[this] == true) return;
    progressJournalWriteChain = progressJournalWriteChain
        .catchError((Object _, StackTrace _) {})
        .then((_) => _deleteProgressJournalRaw());
    await progressJournalWriteChain;
  }

  List<CharacterArt> artiBase() {
    return [
      CharacterArt(
        nome: 'Prima Art',
        tipo: 'Oculum Art',
        descrizione: 'La prima manifestazione del potere personale.',
        sbloccata: true,
        openName: 'Open della Prima Art',
        openDescription:
            'Si sblocca quando tutte le Skill della Prima Art arrivano al livello 3.',
        openBuff: '@???',
        openSkill: 'Forma completa della Prima Art.',
        skills: [
          ArtSkill(nome: 'Prima Skill', livello: 0),
          ArtSkill(nome: 'Seconda Skill', livello: 0),
          ArtSkill(nome: 'Terza Skill', livello: 0),
        ],
      ),
      CharacterArt(
        nome: 'Seconda Art',
        tipo: '???',
        descrizione: 'Una seconda via ancora da comprendere.',
        sbloccata: false,
        openName: 'Open della Seconda Art',
        openDescription:
            'Si sblocca quando tutte le Skill della Seconda Art arrivano al livello 3.',
        openBuff: '@???',
        openSkill: 'Forma completa della Seconda Art.',
        skills: [
          ArtSkill(nome: 'Prima Skill', livello: 0),
          ArtSkill(nome: 'Seconda Skill', livello: 0),
          ArtSkill(nome: 'Terza Skill', livello: 0),
        ],
      ),
      CharacterArt(
        nome: 'Terza Art',
        tipo: '???',
        descrizione: 'Una terza forma del destino.',
        sbloccata: false,
        openName: 'Open della Terza Art',
        openDescription:
            'Si sblocca quando tutte le Skill della Terza Art arrivano al livello 3.',
        openBuff: '@???',
        openSkill: 'Forma completa della Terza Art.',
        skills: [
          ArtSkill(nome: 'Prima Skill', livello: 0),
          ArtSkill(nome: 'Seconda Skill', livello: 0),
          ArtSkill(nome: 'Terza Skill', livello: 0),
        ],
      ),
    ];
  }

  void _fillEmptyArtOpenFields(CharacterArt art, CharacterArt baseArt) {
    if(art.riteGrimoire!=null)return;
    if (art.openName.trim().isEmpty) art.openName = baseArt.openName;
    if (art.openDescription.trim().isEmpty) {
      art.openDescription = baseArt.openDescription;
    }
    if (art.openBuff.trim().isEmpty) art.openBuff = baseArt.openBuff;
    if (art.openSkill.trim().isEmpty) art.openSkill = baseArt.openSkill;
  }

  void assicuraArtiBase() {
    final base = artiBase();

    final firstWeak = arti.indexWhere(oculumIsMonsterWeakOpen);
    final normalCount = arti
        .where((art) => !oculumIsMonsterWeakOpen(art))
        .length;
    if (firstWeak >= 0 && normalCount < base.length) {
      arti.insertAll(firstWeak, base.skip(normalCount));
    } else if (arti.isEmpty) {
      arti.addAll(base);
    } else {
      while (arti.length < base.length) {
        arti.add(base[arti.length]);
      }
    }

    for (final art in arti) {
      if (oculumIsMonsterWeakOpen(art)) continue;
      while (art.skills.length < 3) {
        art.skills.add(
          ArtSkill(nome: '${t('Skill', 'Skill')} ${art.skills.length + 1}'),
        );
      }
      final maxLevel = artMaxLevel(art);
      for (final skill in art.skills) {
        skill.livello = skill.livello.clamp(0, maxLevel).toInt();
      }

      final index = arti.indexOf(art);
      if (index >= 0 && index < base.length && !oculumIsAnymareapArt(art)) {
        _fillEmptyArtOpenFields(art, base[index]);
      }
    }
  }

  void programmaSalvataggio({
    bool invalidateCaches = true,
    bool deferCacheInvalidation = false,
    Duration delay = const Duration(milliseconds: 1800),
  }) {
    notifyReferenceDetailChanged();
    grantFirstStatThresholdSkill();
    ensureActiveSlimeForm();
    salvataggioMutazioneRevisione++;
    salvataggioMutazioneNota = true;
    if (appOculumInBackground || appOculumFocusTransition) {
      autosavePendingAfterFocusTransition = true;
      autosaveTimer?.cancel();
      autosaveTimer = null;
      return;
    }

    if (invalidateCaches && !deferCacheInvalidation) {
      // Il salvataggio deve invalidare i calcoli, ma non ridisegnare tutte le
      // card Oculus: le operazioni che cambiano davvero quei valori usano i
      // notifier mirati dedicati.
      invalidateDerivedDataCaches(notifyHiddenEyeCards: false);
    }
    if (!loadingThresholdSheet) clearNormalShieldBreakPenaltyIfProtected();
    autosaveTimer?.cancel();

    autosaveTimer = Timer(delay, () {
      autosaveTimer = null;
      if (salvataggioBloccatoPerErrore) {
        debugPrint(
          'Autosave bloccato: il salvataggio precedente non deve essere sovrascritto.',
        );
        return;
      }

      if (invalidateCaches && deferCacheInvalidation) {
        invalidateDerivedDataCaches(notifyHiddenEyeCards: false);
      }
      unawaited(salvaDati());
    });
  }

  String firmaContenutoSalvataggio(Map<String, dynamic> data) {
    return _oculumSaveContentSignature(data);
  }

  Future<String> firmaContenutoSalvataggioNonBloccante(
    Map<String, dynamic> data,
  ) async {
    if (kIsWeb) return _oculumSaveContentSignature(data);
    try {
      return await compute(
        _oculumSaveContentSignature,
        data,
        debugLabel: 'oculum-save-content-signature',
      );
    } catch (error) {
      debugPrint('Save signature fallback on main isolate: $error');
      return _oculumSaveContentSignature(data);
    }
  }

  Future<({String encoded, String contentSignature})>
  codificaSalvataggioPerStorage(Map<String, dynamic> data) async {
    Map<String, String> encoded;
    if (kIsWeb) {
      encoded = _encodeOculumSavePayloadForStorage(data);
    } else {
      try {
        encoded = await compute(
          _encodeOculumSavePayloadForStorage,
          data,
          debugLabel: 'oculum-save-encode',
        );
      } catch (error) {
        debugPrint('Save encode fallback on main isolate: $error');
        encoded = _encodeOculumSavePayloadForStorage(data);
      }
    }

    return (
      encoded: encoded['encoded'] ?? jsonEncode(data),
      contentSignature:
          encoded['contentSignature'] ?? firmaContenutoSalvataggio(data),
    );
  }

  Map<String, dynamic> statoVuotoPersonaggio({
    String nome = '???',
    String tipo = 'Personaggio',
    int livello = 0,
    int grado = 0,
    int fortunaIniziale = _OculumHomePageState.initialMagicalLuck,
  }) {
    return {
      'nome': nome,
      'tipoScheda': tipo,
      'razza': '',
      'livello': livello.toString(),
      'grado': grado.toString(),
      'exp': '0',
      'expNomePersonalizzato': '',
      'puoEssereOsservato': false,
      'osservazionePuntiDaAssegnare': 0,
      'osservazioneStatScelta': 'Resilienza',
      'osservazioneStatAssegnata': '',
      'osservazionePuntiAssegnati': <String, int>{
        'resilienza': 0,
        'volonta': 0,
        'materia': 0,
        'oculum': 0,
      },
      'osservazionePuntiApplicati': false,
      'resilienza': tipo == 'Mostro' ? '6' : '3',
      'volonta': tipo == 'Mostro' ? '3' : '1',
      'materia': tipo == 'Mostro' ? '3' : '0',
      'oculum': tipo == 'Mostro' ? '2' : '1',
      'currentResilienza': tipo == 'Mostro' ? '6' : '3',
      'currentVolonta': tipo == 'Mostro' ? '3' : '1',
      'currentMateria': tipo == 'Mostro' ? '3' : '0',
      'currentOculum': tipo == 'Mostro' ? '2' : '1',
      'normalCurrentOculum': tipo == 'Mostro' ? 2 : 1,
      'temporaryOculum': 0,
      'temporaryOculumRollsRemaining': 0,
      'oculumAddormentato': false,
      'oculumAddormentatoRiposiBrevi': 0,
      'oculumAddormentatoRiposiLunghi': 0,
      'consumoElevato': false,
      'conditions': <Map<String, dynamic>>[],
      'conditionDefinitionOverrides': <String, Map<String, dynamic>>{},
      'conditionControlProtectionUntilTurn': <String, int>{},
      'activeGameMod': '',
      'oculusModData': oculusDefaultCharacterData(),
      'maxOculum': tipo == 'Mostro' ? 2 : 1,
      'currentHp':
          '${(tipo == 'Mostro' ? 6 : 3) * oculumHpMultiplierForGrade(grado, level: livello)}',
      'hpTemp': '0',
      'hpTempBonusConsumati': 0,
      'scudo': '0',
      'scudoBonusConsumati': 0,
      'scudoCritico': '0',
      'scudoOculum': '0',
      'scudoOculumMax': '0',
      'attaccoRapido': '0',
      'cmRapido': '0',
      'difesaRapida': '0',
      'reazioni': '1',
      'reazioniVeloci': '0',
      'buffMalusRapidi': '',
      'rebirthato': false,
      'trainingBonusUsedSinceLongRest': false,
      'linguaInglese': false,
      'tutorialCompletato': false,
      'modalitaDesktop':
          !kIsWeb && defaultTargetPlatform == TargetPlatform.windows,
      'modalitaVeloce': false,
      'modalitaLeggera': false,
      'desktopSideMenuOpen':
          !kIsWeb && defaultTargetPlatform == TargetPlatform.windows,
      'background':
          'Scrivi qui il passato, lo scopo, i legami, le paure e il destino del personaggio.',
      'notePersonaggio': '',
      'spriteAssetPath': '',
      'textAttachments': <String, List<Map<String, dynamic>>>{},
      'obser': '0',
      'ascensionDust': '0',
      'ispirazioni': oculumNewSheetInspirations.toString(),
      'superIspirazioni': oculumNewSheetSuperInspirations.toString(),
      'ispirazioniOculum': oculumNewSheetInspirationsOculum.toString(),
      'karma': '0',
      'follia': '0',
      'folliaDaMostri': false,
      'illnessArtSbloccata': false,
      'oculumTiroPreparato': '0',
      'cenere': '0',
      'sessioniSenzaBisogni': '0',
      'giorniSenzaCiboAcqua': '0',
      'oculumCurrentDay': '1',
      'statoForzaAttivo': '',
      'statoForzaPronto': true,
      'statoForzaTiriRimanenti': 0,
      'nucleoPotenzaBonusDanniPercentuale': 0,
      'nucleoPotenzaIntegritaPersa': 0,
      'malusTiriOculumPostEsplosione': 0,
      'aggiustaNucleoUsato': false,
      'personaggioSvenuto': false,
      'sottoStress': false,
      'sottoStressManuale': false,
      'stressStatConsumptionProgress': <String, int>{},
      'cenereSvenimentoUltimoControllo': 0,
      'personaggioCaduto': false,
      'feriteMorte': 0,
      'volontaVitale': 0,
      'tempResilienza': 0,
      'tempVolonta': 0,
      'tempMateria': 0,
      'tempOculum': 0,
      'ascensionDustTempResilienza': 0,
      'ascensionDustTempVolonta': 0,
      'ascensionDustTempMateria': 0,
      'ascensionDustTempOculum': 0,
      'ascensionDustUsataOggi': 0,
      'ascensionDustCombat': <String, dynamic>{},
      'ascensionDustDropSinceLongRest': 0,
      'ascensionDustPermanentiInAttesa': 0,
      'ascensionDustStatProgress': <String, int>{},
      'ascensionDustIntegritaMassimaBonus': 0,
      'ascensionDustSottotrattiTemporanei': <String, int>{},
      'playerReportedTurn': 0,
      'automaticAshLastCheckedTurn': 0,
      'activeStructuredEffects': <Map<String, dynamic>>[],
      'schivateOculumConsumate': 0,
      'schivateOculumBonus': 0,
      'schivateOculumRimosseManualmente': 0,
      'schivataOculumRiduzionePronta': 0,
      'schivataOculumEtichettaPronta': '',
      'scudoSalvataggioAttivo': false,
      'vantaggioTiroSelezionato': 'Normale',
      'difficoltaTiro': '0',
      'dannoOltreDifesa': false,
      'dannoOltreScudi': false,
      'dannoBonusScudoPercent': '0',
      'expMilestoneRegenClaimed': 0,
      'expHundredRegenRemainder': 0,
      'raccoltaResilienzaSpesa': 0,
      'raccoltaVolontaSpesa': 0,
      'raccoltaMateriaSpesa': 0,
      'raccoltaOculumSpesa': 0,
      'levelUpDaAssegnare': 0,
      'monsterStatPoints': tipo.toLowerCase().contains('mostro')
          ? livello * oculumMonsterStatPointsPerLevel(tipo) +
                grado * oculumMonsterStatPointsPerGrade(tipo)
          : 0,
      'titoli': [],
      'trattiRazziali': [],
      'inventario': [],
      'personalRecipes': <Map<String, dynamic>>[],
      'favoriteRecipeIds': <String>[],
      'craftingDemandQuantities': <String, int>{},
      'selectedForgeTemplateId': '',
      'skills': [],
      'arti': artiBase().map((x) => x.toJson()).toList(),
      'diarioPagine': [],
      'journalEntries': [],
      'diaryEntityRoles': [],
      'diaryKnowledgeSync': <String, dynamic>{},
      'draftNotes': [],
      'hiddenEyeStats': defaultHiddenEyeStats().map((x) => x.toJson()).toList(),
      'reputations': defaultReputations().map((x) => x.toJson()).toList(),
      'reputationsManuallyCleared': false,
      'logEventi': [],
      'campaignDifficulty': 'normale',
      'fortuna': fortunaIniziale,
      'scannerRiposiLunghi': 0,
      'fateTokens': 0,
      'userGuiScale': 1.0,
      'diarioRewardClaimedCount': 0,
      'campaignDifficultyStarterClaimed': false,
      'easyDifficultyShieldClaimed': false,
      'primaryColor': _OculumHomePageState.defaultPrimaryColor.toARGB32(),
      'secondaryColor': _OculumHomePageState.defaultSecondaryColor.toARGB32(),
      'tertiaryColor': _OculumHomePageState.defaultTertiaryColor.toARGB32(),
      'eyeUtilityColor': _OculumHomePageState.defaultEyeUtilityColor.toARGB32(),
      'backgroundTopColor': _OculumHomePageState.defaultBackgroundTopColor
          .toARGB32(),
      'backgroundMidColor': _OculumHomePageState.defaultBackgroundMidColor
          .toARGB32(),
      'backgroundBottomColor': _OculumHomePageState.defaultBackgroundBottomColor
          .toARGB32(),
      'eyePupilGlowColor': _OculumHomePageState.defaultEyePupilGlowColor
          .toARGB32(),
      'colorPreset': 'classic_reliquary',
      'colorDecorationPresetId': 'none',
      'colorGuiPresetId': 'classic_reliquary',
      'themeDecorationOpacityScale': 1.0,
      'themeDecorationGlowScale': 1.0,
      'themeDecorationIntensityScale': 1.0,
      'unlockedColorThemeIds': ['classic_reliquary'],
      'filtroPrimario': 'Tutti',
      'filtroSecondario': 'Tutti',
      'filtroTerziario': 'Tutti',
      'filtroExtraOcchio': 'Tutti',
      'filtroAmbiente': 'Tutti',
      'immaginePersonaggioBase64': '',
      'usaBarraVita': true,
      'stileBarraVita': 'base_dinamica',
      'stileCarattereApp': 'leggibile',
      'temiOldSchool': false,
      'nuovoDesignOculum': 'cattedrale',
      'mostraDannoCuraScheda': true,
      'mostraSempreColpito': false,
      'mostraStrumentiManualeRapidi': true,
      'mostraBorsaCompatta': true,
      'mostraPartyScheda': true,
      'mostraTastiRapidiIndice': true,
      'mostraValoriEditabiliScheda': true,
      'scalaExpAutomatica': true,
      'sottraiStatsDaExpAggiunta': true,
      'mostraSempreScudoOculum': false,
      'coMasterCanSetCoMaster': false,
      'coMasterCanEditSheets': false,
      'masterKickRequiresConfirmation': true,
      'masterEnemyFullSheetVisibility': false,
      'masterPublicDiceVisible': false,
      'masterAskPublicDiceConfirmation': true,
      'relayAutoReconnect': true,
      'relayServerUrl': '',
      'relayRoomCode': '',
      'oculumUsername': '',
      'id': '',
      'sheetTag': '',
      'localUpdatedAt': DateTime.now().toIso8601String(),
      'inMasterParty': false,
      'countsForPartyStats': true,
      'masterSideOverride': '',
      'realtimeRevokedAccessTags': <String>[],
      'partyMembri': [],
      'fonteExpSelezionata': 'normale',
      'enemyGradeExp': '0',
      'elementColorOverrides': <String, int>{},
      'customDamageTypes': <String>[],
      'oculumStatFormulaColor': const Color(0xFF8B5CF6).toARGB32(),
    };
  }

  Map<String, dynamic> statoCorrenteJson() =>
      captureSheetWithoutOpposingChaos(_sheetSnapshotJson);

  Map<String, dynamic> _sheetSnapshotJson() {
    assicuraTagSchede();
    recordStatMilestoneOrder();
    final titoloPubblico = titoloSempreVisibile;
    // The old live editor can reference one lot twice. JSON would turn the
    // aliases into distinct, spendable packs. Never merge by name or weight.
    Set<InventoryItem>? savedRawLots;
    bool keepEntry(InventoryItem item) =>
        item.nome.trim() != _rawVitalium ||
        oculumAvailableRawVitaliumGrams(item) == 0 ||
        !canEquipInventoryItem(item) ||
        (savedRawLots ??= Set<InventoryItem>.identity()).add(item);

    final vitals = OculumPersistentVitalsSnapshot(
      normalCurrentOculum: normalCurrentOculum(),
      temporaryOculum: temporaryOculum,
      temporaryOculumRollsRemaining: temporaryOculumRollsRemaining,
      currentHp: hpCorrenti(),
      // The loader restores this manual pool and reapplies active bonuses.
      // Saving the total would grant the same threshold HP on every switch.
      temporaryHp: max(0, leggiNumero(hpTempController)),
      difficulty: campaignDifficulty,
    );

    return {
      'nome': nomeController.text,
      'statThresholdReward': statThresholdReward,
      'titoloSempreVisibileNome': titoloPubblico?.nome ?? '',
      'titoloSempreVisibileLeggenda': titoloPubblico?.leggenda ?? '',
      'tipoScheda': tipoSchedaController.text,
      'razza': razzaController.text,
      'livello': livelloController.text,
      'grado': gradoController.text,
      'exp': expController.text,
      'expNomePersonalizzato': expNomePersonalizzatoController.text,
      'puoEssereOsservato': puoEssereOsservato,
      'osservazionePuntiDaAssegnare': osservazionePuntiDisponibili(),
      'osservazioneStatScelta': osservazioneStatScelta,
      'osservazioneStatAssegnata': osservazioneStatAssegnataCompatibile(),
      'osservazionePuntiAssegnati': Map<String, int>.from(
        osservazionePuntiAssegnati,
      ),
      'osservazionePuntiApplicati': osservazionePuntiApplicati,
      'resilienza': resilienzaController.text,
      'volonta': volontaController.text,
      'materia': materiaController.text,
      'oculum': oculumController.text,
      'currentResilienza': currentResilienza().toString(),
      'currentVolonta': currentVolonta().toString(),
      'currentMateria': currentMateria().toString(),
      'currentOculum': currentOculum().toString(),
      ...vitals.toJson(),
      'oculumAddormentato': oculumAddormentato,
      'oculumAddormentatoRiposiBrevi': oculumAddormentatoRiposiBrevi,
      'oculumAddormentatoRiposiLunghi': oculumAddormentatoRiposiLunghi,
      'consumoElevato': consumoElevato,
      // Explicitly save the last condition's removal. Omitting this field
      // would merge the previous non-empty list back into the saved sheet.
      'conditions': activeConditions
          .map((condition) => condition.toJson())
          .toList(growable: false),
      if (conditionImmunities.isNotEmpty)
        'conditionImmunities': conditionImmunities.toList(growable: false),
      if (conditionDefinitionOverrides.isNotEmpty)
        'conditionDefinitionOverrides': conditionDefinitionOverrides,
      if (conditionControlProtectionUntilTurn.isNotEmpty)
        'conditionControlProtectionUntilTurn':
            conditionControlProtectionUntilTurn,
      if (activeGameMod.isNotEmpty) 'activeGameMod': activeGameMod,
      'oculusModData': oculusModActive
          ? _oculusSnapshot(oculusModData)
          : oculusModData,
      'maxOculum': oculumMassimo(),
      'partialAwakeningHalfHpTriggered':
          schedePersonaggio.isNotEmpty &&
              schedaCorrente >= 0 &&
              schedaCorrente < schedePersonaggio.length
          ? readBoolValue(
              schedePersonaggio[schedaCorrente]['partialAwakeningHalfHpTriggered'],
            )
          : false,
      'hpTempBonusConsumati': hpTempBonusConsumati,
      'scudo': scudoController.text,
      'scudoBonusConsumati': scudoBonusConsumati,
      'scudoCritico': '$_personalCriticalShields',
      'scudoOculum': scudoOculumController.text,
      'scudoOculumMax': scudoOculumMaxController.text,
      'attaccoRapido': attaccoRapidoController.text,
      'cmRapido': cmRapidoController.text,
      'vcRapido': vcRapidoController.text,
      'incomingDamageElement': incomingDamageElement,
      'incomingDamagePresets': _SavedResistanceMap.encode(incomingDamagePresets),
      'assignableSubtraitPoints': assignableSubtraitPoints,
      'difesaRapida': difesaRapidaController.text,
      'reazioni': reazioniController.text,
      'reazioniVeloci': reazioniVelociController.text,
      'buffMalusRapidi': buffMalusRapidiController.text,
      'derivedResilienzaTotal': resilienzaTotale(),
      'derivedVolontaTotal': volontaTotale(),
      'derivedMateriaTotal': materiaTotale(),
      'derivedOculumTotal': oculumTotale(),
      'derivedRewardTotalPower': currentEncounterRewardTotalPower(),
      'derivedMaxHp': maxHp(),
      'hpGradeMultiplier': moltiplicatoreHp(),
      'derivedDanno': dannoTotale(),
      'derivedDifesa': difesa(),
      'derivedVC': vc(),
      'derivedCM': cm(),
      'derivedIniziativa': iniziativa(),
      'derivedUnwoundedIniziativa': iniziativaNonFerita(),
      'derivedRiflessi': sheetReflexesAt(schedaCorrente),
      'derivedVelo': escapeSubtraitAt(schedaCorrente, 'velo'),
      'derivedPercezione': escapeSubtraitAt(schedaCorrente, 'percezione'),
      'derivedMovementLevelAdjusted': true,
      'derivedMovementBase': movimentoBase(),
      'derivedMovementBeforeConditions': movimentoPrimaCondizioni(),
      'derivedMovementConditionFlat': conditionFlatModifier(
        OculumConditionTarget.movimento,
      ),
      'derivedMovimento': movimento(),
      'derivedUnwoundedMovimento': movimentoNonFerito(),
      'derivedHpTempBonus': hpTemp() - vitals.temporaryHp,
      'derivedNormalShieldBonus': _normalShieldBonus,
      'derivedAdditionalShield': posteaTransformShieldRemaining +
          volenterosiShieldRemaining +
          stoneguardShieldRemaining,
      'derivedScudoOculum': scudoOculum(),
      'derivedScudoOculumMax': scudoOculumMax(),
      'derivedReazioni': reazioniTotali(),
      'derivedReazioniVeloci': reazioniVelociTotali(),
      'rebirthato': rebirthato,
      'trainingBonusUsedSinceLongRest': readBoolValue(
        schedePersonaggio.isNotEmpty &&
                schedaCorrente >= 0 &&
                schedaCorrente < schedePersonaggio.length
            ? schedePersonaggio[schedaCorrente]['trainingBonusUsedSinceLongRest']
            : false,
      ),
      'linguaInglese': linguaInglese,
      'tutorialCompletato': tutorialCompletato,
      'homeArtworkChoice': homeArtworkChoice,
      'modalitaDesktop': modalitaDesktop,
      'modalitaVeloce': modalitaVeloce,
      'modalitaLeggera': modalitaLeggera,
      'desktopSideMenuOpen': desktopSideMenuOpen,
      'background': backgroundController.text,
      'notePersonaggio': notePersonaggioController.text,
      'spriteAssetPath':
          schedaCorrente >= 0 && schedaCorrente < schedePersonaggio.length
          ? '${schedePersonaggio[schedaCorrente]['spriteAssetPath'] ?? ''}'
          : '',
      'textAttachments': textAttachments.map(
        (key, value) => MapEntry(
          key,
          value.map((item) => Map<String, dynamic>.from(item)).toList(),
        ),
      ),
      'obser': obserController.text,
      'relicArtPackId':
          oculumSheetRelicSelections.value[currentSheetScrollId()] ?? '',
      'masterAssignedThemeIds': masterAssignedThemeIds.toList()..sort(),
      'faunaPublic': {
        _elementalSphereIceInstanceKey: _activeElementalSphereIceInstance,
        if (_canThawElementalSphereIceWithHeat()) _elementalSphereHeatKey: true,
        if (elementalSphereSoulSeparated) 'elementalSphereSoulSeparated': true,
        'wingFlightWingsVisible': wingFlightWingsVisibleAt(schedaCorrente),
        'wingCarryEligible': wingCarryEligibleAt(schedaCorrente),
        'evergreenDisguiseProtected': evergreenDisguiseProtected,
        'banditVendetta': planarState['banditVendetta'] == true,
        _necthrallPublicHelp: _marionettistaHelpValueAt(schedaCorrente),
        'solarFaceUncovered': solarFaceUncovered,
        if (isArmadilloCreature) 'armadillo': armadilloPublicState,
        'bottledCloudFastReactions': bottledCloudFastReactionBonus,
        if (faunaCurrentMonsterId == 'nuvola_in_bottiglia')
          'bottledCloudPhase': bottledCloudPhaseNumber,
        if (faunaCurrentMonsterId == oculumImbrytoadId)
          _imbrytoadSpitKey: imbrytoadSpitWindow,
        if (oculumIsMinorConstructSpecies(faunaCurrentMonsterId))
          'minorConstructCoreExposed': minorConstructCoreExposed,
        if (isRunicGolemCoreCreature)
          'runicGolemCoreExposed': runicGolemCoreExposed,
        if (oculumRhinoStoneguardMonsterIds.contains(faunaCurrentMonsterId))
          _rhinoCorePublicKey: babyRockRhinoCorePublic,
      },
      'precisionBodyParts': publicPrecisionBodyParts,
      'homeArtworkFollowsTheme': homeArtworkFollowsTheme,
      if (merchantStock.isNotEmpty) 'merchantStock': merchantStock,
      'merchantStockSessionId': merchantStockSessionId,
      if (merchantProfiles.isNotEmpty) 'merchantProfiles': merchantProfiles,
      'selectedPlaneId': selectedPlaneId,
      for (final key in [
        'planarRuntime',
        _slimeFormLearnedField,
        'receivedPartyQuestRewards',
        'lastDamageSourceTag',
        'lastDamageTitleItemIds',
          _nonLethalAttackKey,
          _nonLethalManualKey,
        'friendlyFireDowned',
        'trainingDowned',
        'lastDamagePowerRecord',
        'eyeMemoryNotes',
        'alchemyPet',
        'alchemyPetOwnerTag',
        'meccanioOwnerTag',
        'eyeMemoryDeaths',
        'eyeMemoryEscapes',
        'eyeMemoryResurrections',
        'skullFormOriginal',
        'skullFormHitsRemaining',
        'skullFormName',
        'planePressurePenalty',
        'planePressureRolled',
        'planePressureDoubleCriticalIds',
        'magicalLuckCriticalIds',
        'necromancyOwnerTurnExpires',
        _summonPlacementOwnerField,
      ])
        if (schedaCorrente >= 0 &&
            schedaCorrente < schedePersonaggio.length &&
            schedePersonaggio[schedaCorrente].containsKey(key))
          key: schedePersonaggio[schedaCorrente][key],
      'merchantActiveProfileId': merchantActiveProfileId,
      if (merchantHerbalEffects.isNotEmpty)
        'merchantHerbalEffects': merchantHerbalEffects,
      'merchantDustPurchasedSinceLongRest': merchantDustPurchasedSinceLongRest,
      'merchantDustPurchaseCount': merchantDustPurchaseCount,
      'ascensionDust': ascensionDustController.text,
      'ispirazioni': ispirazioniController.text,
      'superIspirazioni': superIspirazioniController.text,
      'ispirazioniOculum': ispirazioniOculumController.text,
      'combatHelpPending':
          schedaCorrente >= 0 && schedaCorrente < schedePersonaggio.length
          ? readIntValue(schedePersonaggio[schedaCorrente]['combatHelpPending'])
          : 0,
      if (schedaCorrente >= 0 &&
          schedaCorrente < schedePersonaggio.length &&
          schedePersonaggio[schedaCorrente][_necthrallGranted] == true)
        _necthrallGranted: true,
      'combatDefenseRollIds': combatDefenseRollIds.toList(),
      'coreMasteryPoints': Map<String, int>.from(coreMasteryPoints),
      'esperienzaCriticaStatistiche': Map<String, int>.from(
        esperienzaCriticaStatistiche,
      ),
      'karma': karmaController.text,
      'follia': folliaController.text,
      'folliaDaMostri': folliaDaMostri,
      'illnessArtSbloccata': illnessArtSbloccata,
      'oculumTiroPreparato': oculumTiroPreparato().toString(),
      'cenere': cenereController.text,
      'sessioniSenzaBisogni': sessioniSenzaBisogniController.text,
      'giorniSenzaCiboAcqua': giorniSenzaCiboAcquaController.text,
      'oculumCurrentDay': oculumCurrentDayController.text,
      'statoForzaAttivo': statoForzaAttivo,
      'statoForzaPronto': statoForzaPronto,
      'statoForzaTiriRimanenti': statoForzaTiriRimanenti,
      'nucleoPotenzaBonusDanniPercentuale': nucleoPotenzaBonusDanniPercentuale,
      'nucleoPotenzaIntegritaPersa': nucleoPotenzaIntegritaPersa,
      'malusTiriOculumPostEsplosione': malusTiriOculumPostEsplosione,
      'aggiustaNucleoUsato': aggiustaNucleoUsato,
      'personaggioSvenuto': personaggioSvenuto,
      'sottoStress': sottoStress,
      'sottoStressManuale': sottoStressManuale,
      if (stressStatConsumptionProgress.isNotEmpty)
        'stressStatConsumptionProgress': stressStatConsumptionProgress,
      'cenereSvenimentoUltimoControllo': cenereSvenimentoUltimoControllo,
      'personaggioCaduto': personaggioCaduto,
      'feriteMorte': feriteMorte,
      'volontaVitale': volontaVitale,
      'tempResilienza': tempResilienza,
      'progressionSurge': progressionSurge.toJson(),
      'memoryInspiration': memoryInspiration.toJson(),
      'consumedFoodBonuses': consumedFoodBonuses,
      'fatePactUsed': fatePactUsed,
      'showPageGuidance': showPageGuidance,
      'referenceOculumFlames': referenceOculumFlames,
      'campaignBackgroundMode': campaignBackgroundMode,
      'manualHpMaximumAdjustment': manualHpMaximumAdjustment,
      'artSwitchActionDebt': artSwitchActionDebt,
      'artSwitchReactionDebt': artSwitchReactionDebt,
      'realtimeVisibleInitiativeSnapshot': realtimeVisibleInitiativeSnapshot,
      'encounterPlayerIdentities': encounterPlayerIdentities,
      'tempVolonta': tempVolonta,
      'tempMateria': tempMateria,
      'tempOculum': tempOculum,
      'slotMachineRollsEnabled': slotMachineRollsEnabled,
      'slotMachineSuccessChance': slotMachineSuccessChance,
      'slotFortuneUsedThisLongRest': slotFortuneUsedThisLongRest,
      'ascensionDustTempResilienza': ascensionDustTempResilienza,
      'ascensionDustTempVolonta': ascensionDustTempVolonta,
      'ascensionDustTempMateria': ascensionDustTempMateria,
      'ascensionDustTempOculum': ascensionDustTempOculum,
      'ascensionDustUsataOggi': ascensionDustUsataOggi,
      'ascensionDustCombat': ascensionDustCombat.toJson(),
      'ascensionDustDropSinceLongRest': ascensionDustDropSinceLongRest,
      'ascensionDustPermanentiInAttesa': ascensionDustPermanentiInAttesa,
      if (ascensionDustStatProgress.isNotEmpty)
        'ascensionDustStatProgress': ascensionDustStatProgress,
      'ascensionDustIntegritaMassimaBonus': ascensionDustIntegritaMassimaBonus,
      if (ascensionDustSottotrattiTemporanei.isNotEmpty)
        'ascensionDustSottotrattiTemporanei':
            ascensionDustSottotrattiTemporanei,
      'playerReportedTurn': playerReportedTurn,
      'automaticAshLastCheckedTurn': automaticAshLastCheckedTurn,
      if (activeStructuredEffects.isNotEmpty)
        'activeStructuredEffects': activeStructuredEffects
            .map((effect) => Map<String, dynamic>.from(effect))
            .toList(growable: false),
      if (heroicNursePendingBattleBuff != null)
        'heroicNursePendingBattleBuff': Map<String, dynamic>.from(
          heroicNursePendingBattleBuff!,
        ),
      'schivateOculumConsumate': schivateOculumConsumate,
      'schivateOculumBonus': schivateOculumBonus,
      'schivateOculumRimosseManualmente': schivateOculumRimosseManualmente,
      'schivataOculumRiduzionePronta': schivataOculumRiduzionePronta,
      'schivataOculumEtichettaPronta': schivataOculumEtichettaPronta,
      'scudoSalvataggioAttivo': scudoSalvataggioAttivo,
      'vantaggioTiroSelezionato': vantaggioTiroSelezionato,
      'difficoltaTiro': difficoltaTiroController.text,
      'dannoOltreDifesa': dannoOltreDifesa,
      'dannoOltreScudi': dannoOltreScudi,
      'dannoBonusScudoPercent': dannoBonusScudoPercentController.text,
      'expMilestoneRegenClaimed': expMilestoneRegenClaimed,
      'expHundredRegenRemainder': expHundredRegenRemainder,
      'raccoltaResilienzaSpesa': raccoltaResilienzaSpesa,
      'raccoltaVolontaSpesa': raccoltaVolontaSpesa,
      'raccoltaMateriaSpesa': raccoltaMateriaSpesa,
      'raccoltaOculumSpesa': raccoltaOculumSpesa,
      'presaMaterialiGrammi': presaMaterialiGrammi,
      'presaMaterialiSpesiGrammi': _presaMaterialiSpesiGrammi,
      if (_presaMaterialiLivelli.isNotEmpty)
        'presaMaterialiLivelli': _presaMaterialiLivelli,
      'presaMaterialiBonusTemporaneoGrammi':
          presaMaterialiBonusTemporaneoGrammi,
      if (skillActivationSpentResources.isNotEmpty)
        'skillActivationSpentResources': skillActivationSpentResources.map(
          (key, value) => MapEntry(key, Map<String, num>.from(value)),
        ),
      'levelUpDaAssegnare': levelUpDaAssegnare,
      'monsterStatPoints': monsterStatPoints,
      'titoli': titoli.map((x) => x.toJson()).toList(),
      'trattiRazziali': trattiRazziali.map((x) => x.toJson()).toList(),
      'inventario': [
        for (final item in inventario)
          if (keepEntry(item)) item.toJson(),
      ],
      if (personalRecipes.isNotEmpty)
        'personalRecipes': personalRecipes
            .map((recipe) => recipe.toJson())
            .toList(growable: false),
      if (favoriteRecipeIds.isNotEmpty)
        'favoriteRecipeIds': favoriteRecipeIds.toList(growable: false),
      if (craftingDemandQuantities.isNotEmpty)
        'craftingDemandQuantities': Map<String, int>.from(
          craftingDemandQuantities,
        ),
      if (selectedForgeTemplateId.isNotEmpty)
        'selectedForgeTemplateId': selectedForgeTemplateId,
      'skills': skills.map((x) => x.toJson()).toList(),
      'arti': arti.map((x) => x.toJson()).toList(),
      'diarioPagine': List<String>.from(diarioPagine),
      'journalEntries': journalEntries.map((x) => x.toJson()).toList(),
      'diaryEntityRoles': diaryRoleLedger.toJson(),
      'diaryKnowledgeSync': diaryKnowledgeSync.toJson(),
      'statGemOverflow': Map<String, int>.from(statGemOverflow),
      'tutorialSubtraitAllocation': Map<String, int>.from(
        appliedTutorialSubtraitPoints,
      ),
      'tutorialMonsterOrigin': tutorialMonsterOrigin,
      'draftNotes': draftNotes.map((x) => x.toJson()).toList(),
      'hiddenEyeStats': hiddenEyeStats.map((x) => x.toJson()).toList(),
      'reputations': reputations.map((x) => x.toJson()).toList(),
      'reputationFolders': reputationFolders.toList(),
      'chainedFateCompletedIds': chainedFateCompletedIds.toList(),
      'fateArtSlotMilestones': fateArtSlotMilestones.toList(),
      'levelMilestoneClaims': levelMilestoneClaims.toList(),
      'levelMilestoneReserve': levelMilestoneReserve,
      'reputationsManuallyCleared': reputationsManuallyCleared,
      'logEventi': List<String>.from(logEventi),
      'fortuna': fortuna,
      'proponiFortunaDopoTiro': proponiFortunaDopoTiro,
      'scannerRiposiLunghi': scannerRiposiLunghi,
      'fateTokens': fateTokens,
      'userGuiScale': userGuiScale,
      'diarioRewardClaimedCount': diarioRewardClaimedCount,
      'campaignDifficultyStarterClaimed': campaignDifficultyStarterClaimed,
      'easyDifficultyShieldClaimed': easyDifficultyShieldClaimed,
      'primaryColor': primaryColor.toARGB32(),
      'secondaryColor': secondaryColor.toARGB32(),
      'tertiaryColor': tertiaryColor.toARGB32(),
      'eyeUtilityColor': eyeUtilityColor.toARGB32(),
      'backgroundTopColor': backgroundTopColor.toARGB32(),
      'backgroundMidColor': backgroundMidColor.toARGB32(),
      'backgroundBottomColor': backgroundBottomColor.toARGB32(),
      'eyePupilGlowColor': eyePupilGlowColor.toARGB32(),
      'colorPreset': colorPresetSelezionato,
      'colorDecorationPresetId': colorDecorationPresetId,
      'colorGuiPresetId': colorGuiPresetId,
      'themeDecorationOpacityScale': themeDecorationOpacityScale,
      'themeDecorationGlowScale': themeDecorationGlowScale,
      'themeDecorationIntensityScale': themeDecorationIntensityScale,
      'unlockedColorThemeIds': unlockedColorThemeIds.toList()..sort(),
      'filtroPrimario': filtroPrimario,
      'filtroSecondario': filtroSecondario,
      'filtroTerziario': filtroTerziario,
      'filtroExtraOcchio': filtroExtraOcchio,
      'filtroAmbiente': filtroAmbiente,
      'immaginePersonaggioBase64': immaginePersonaggio == null
          ? ''
          : base64Encode(immaginePersonaggio!),
      'usaBarraVita': usaBarraVita,
      'portraitShowEyeBehind': portraitShowEyeBehind,
      'portraitEyeRole': portraitEyeRole,
      'stileBarraVita': stileBarraVita,
      'stileCarattereApp': stileCarattereApp,
      'temiOldSchool': temiOldSchool,
      'nuovoDesignOculum': nuovoDesignOculum,
      'mostraDannoCuraScheda': mostraDannoCuraScheda,
      'mostraSempreColpito': mostraSempreColpito,
      'mostraStrumentiManualeRapidi': mostraStrumentiManualeRapidi,
      'mostraBorsaCompatta': mostraBorsaCompatta,
      'mostraPartyScheda': mostraPartyScheda,
      'mostraTastiRapidiIndice': mostraTastiRapidiIndice,
      'mostraValoriEditabiliScheda': mostraValoriEditabiliScheda,
      'scalaExpAutomatica': scalaExpAutomatica,
      'sottraiStatsDaExpAggiunta': sottraiStatsDaExpAggiunta,
      'mostraSempreScudoOculum': mostraSempreScudoOculum,
      'coMasterCanSetCoMaster': coMasterCanSetCoMaster,
      'coMasterCanEditSheets': coMasterCanEditSheets,
      'masterKickRequiresConfirmation': masterKickRequiresConfirmation,
      'masterEnemyFullSheetVisibility': masterEnemyFullSheetVisibility,
      'masterPublicDiceVisible': masterPublicDiceVisible,
      'masterAskPublicDiceConfirmation': masterAskPublicDiceConfirmation,
      'relayAutoReconnect': relayAutoReconnect,
      'relayServerUrl': relayServerController.text,
      'relayRoomCode': relayRoomController.text,
      'oculumUsername': oculumUsernameController.text,
      'id': sheetTagAt(schedaCorrente),
      'sheetTag': sheetTagAt(schedaCorrente),
      'inMasterParty': sheetInMasterPartyAt(schedaCorrente),
      'countsForPartyStats': sheetCountsForPartyStatsAt(schedaCorrente),
      'masterSideOverride':
          schedaCorrente >= 0 && schedaCorrente < schedePersonaggio.length
          ? '${schedePersonaggio[schedaCorrente]['masterSideOverride'] ?? ''}'
          : '',
      if (schedaCorrente >= 0 &&
          schedaCorrente < schedePersonaggio.length &&
          schedePersonaggio[schedaCorrente]['monsterBookSourceId'] ==
              oculumSoulFighterEliteId &&
          (schedePersonaggio[schedaCorrente][_oculumAnymareapGrantField] ==
                  true ||
              arti.any(oculumIsAnymareapArt)))
        _oculumAnymareapGrantField: true,
      if (planarState[_weldSpiderBeamState] is Map &&
          schedaCorrente >= 0 &&
          schedaCorrente < schedePersonaggio.length &&
          schedePersonaggio[schedaCorrente]['combatConcentrationPending'] ==
              true)
        'combatConcentrationPending': true,
      if (schedaCorrente >= 0 && schedaCorrente < schedePersonaggio.length)
        for (final key in [
          'monsterBookSourceId',
          'weldSpiderBeamGranted',
          'monsterAppearance',
          'monsterBookApprovalRequired',
          'monsterBookApproved',
          'monsterBookApprovedScope',
          'packLeaderPhaseTriggered',
          'packLeaderPhaseBaseMaxHp',
          'combatElementalAdaptation',
          'corruptionMasteryProgress',
          'corruptionRevenge',
          'aberrationPhase',
          'aberrationFinalPhaseTriggered',
          'humanoidRole',
          'monsterLootGenerated',
          'monsterLootGeneratedAt',
          'monsterLootPending',
          'monsterLootDefeatedLevel',
          'monsterLootDefeatedGrade',
          'monsterLootRoll',
        ])
          if (schedePersonaggio[schedaCorrente].containsKey(key))
            key: schedePersonaggio[schedaCorrente][key],
      'realtimeRevokedAccessTags':
          schedaCorrente >= 0 && schedaCorrente < schedePersonaggio.length
          ? currentSheetRevokedAccessTags().toList()
          : <String>[],
      'partyMembri': partyMembri
          .map((x) => Map<String, dynamic>.from(x))
          .toList(),
      'fonteExpSelezionata': fonteExpSelezionata,
      'enemyGradeExp': enemyGradeExpController.text,
      'dannoSubitoPercentuale': _SavedResistanceMap.legacyValue(
        dannoSubitoPercentPerTipo,
        dannoSubitoPercentController.text,
      ),
      if (_SavedResistanceMap.encode(dannoSubitoPercentPerTipo)
          case final percentages when percentages.isNotEmpty)
        'dannoSubitoPercentualePerTipo': percentages,
      'elementColorOverrides': Map<String, int>.from(elementColorOverrides),
      'customDamageTypes': List<String>.from(customDamageTypes),
      'oculumStatFormulaColor': oculumStatFormulaColor.toARGB32(),
    };
  }

  void caricaStatoDaJson(Map<String, dynamic> json) {
    cancelPendingSheetRollReview();
    loadingThresholdSheet = true;
    try {
      _caricaStatoDaJsonConSoglia(json);
    } finally {
      loadingThresholdSheet = false;
    }
  }

  void _caricaStatoDaJsonConSoglia(Map<String, dynamic> json) {
    statThresholdReward = '${json['statThresholdReward'] ?? ''}';
    oculumRepairMojibakeJsonInPlace(json);
    // Internal builders can supply narrow Dart literals (Map<String, bool>
    // or Map<String, int>) before JSON encoding. Normalize the extensible
    // runtime once at this boundary so new ledgers remain writable without
    // changing or discarding custom keys.
    if (json['planarRuntime'] is Map) {
      json['planarRuntime'] = Map<String, dynamic>.from(
        json['planarRuntime'] as Map,
      );
    }
    temporaryOculum = 0;
    temporaryOculumRollsRemaining = 0;
    oculumAddormentato = false;
    oculumAddormentatoRiposiBrevi = 0;
    oculumAddormentatoRiposiLunghi = 0;
    consumoElevato = false;
    activeConditions.clear();
    conditionImmunities
      ..clear()
      ..addAll(
        readStringListValue(json['conditionImmunities'])
            .map((value) => value.trim().toLowerCase())
            .where((value) => value.isNotEmpty),
      );
    conditionDefinitionOverrides.clear();
    conditionControlProtectionUntilTurn.clear();
    activeGameMod = '${json['activeGameMod'] ?? ''}'.trim().toLowerCase();
    oculusModData = oculusNormalizeCharacterData(json['oculusModData']);
    if (json['oculusModData'] is! Map ||
        !(json['oculusModData'] as Map).containsKey('entityKind')) {
      final type = '${json['tipoScheda'] ?? ''}'.toLowerCase();
      oculusModData['entityKind'] = type.contains('mostro')
          ? 'monster'
          : type.contains('npc')
          ? 'npc'
          : 'player';
      oculusModData['monsterRank'] = type.contains('mini')
          ? 'miniBoss'
          : type.contains('boss')
          ? 'boss'
          : 'normal';
    }
    if (activeGameMod == 'oculus') paginaCorrente = 0;
    homeArtworkFollowsTheme = json['homeArtworkFollowsTheme'] == true;
    masterAssignedThemeIds
      ..clear()
      ..addAll(readStringListValue(json['masterAssignedThemeIds']));
    restoreMonsterAppearance(json);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) syncMonsterThemeUnlocks();
    });
    prepareFallenEyeSheet(json);
    nomeController.text = '${json['nome'] ?? '???'}';
    tipoSchedaController.text = '${json['tipoScheda'] ?? 'Personaggio'}';
    razzaController.text = '${json['razza'] ?? ''}';
    livelloController.text = '${json['livello'] ?? '0'}';
    gradoController.text = '${json['grado'] ?? '0'}';
    expController.text = '${json['exp'] ?? '0'}';
    expNomePersonalizzatoController.text =
        '${json['expNomePersonalizzato'] ?? ''}';
    puoEssereOsservato = readBoolValue(json['puoEssereOsservato']);
    osservazioneStatScelta = normalizeObservationStat(
      '${json['osservazioneStatScelta'] ?? 'Resilienza'}',
    );
    osservazioneStatAssegnata = normalizeObservationStat(
      '${json['osservazioneStatAssegnata'] ?? ''}',
      allowEmpty: true,
    );
    osservazionePuntiAssegnati = oculumNormalizeObservationAssignedCounts(
      json['osservazionePuntiAssegnati'],
      legacyAssigned: osservazioneStatAssegnata,
    );
    osservazionePuntiApplicati = readBoolValue(
      json['osservazionePuntiApplicati'],
      fallback:
          puoEssereOsservato &&
          oculumObservationAssignedTotal(osservazionePuntiAssegnati) > 0,
    );
    osservazionePuntiDaAssegnare = osservazionePuntiDisponibili();

    resilienzaController.text = '${json['resilienza'] ?? '3'}';
    volontaController.text = '${json['volonta'] ?? '1'}';
    materiaController.text = '${json['materia'] ?? '0'}';
    oculumController.text = '${json['oculum'] ?? '1'}';
    final hasCurrentResilienza = json.containsKey('currentResilienza');
    final hasCurrentVolonta = json.containsKey('currentVolonta');
    final hasCurrentMateria = json.containsKey('currentMateria');
    final hasCurrentOculum = json.containsKey('currentOculum');
    currentResilienzaController.text = readIntValue(
      json['currentResilienza'],
      fallback: readIntValue(json['resilienza'], fallback: 3),
    ).toString();
    currentVolontaController.text = readIntValue(
      json['currentVolonta'],
      fallback: readIntValue(json['volonta'], fallback: 1),
    ).toString();
    currentMateriaController.text = readIntValue(
      json['currentMateria'],
      fallback: readIntValue(json['materia']),
    ).toString();
    final legacyOculumMax = readIntValue(
      json['maxOculum'],
      fallback: readIntValue(json['oculum'], fallback: 1),
    );
    currentOculumController.text = readIntValue(
      json['currentOculum'],
      fallback: legacyOculumMax,
    ).toString();
    oculumAddormentato = readBoolValue(json['oculumAddormentato']);
    oculumAddormentatoRiposiBrevi = max(
      0,
      readIntValue(json['oculumAddormentatoRiposiBrevi']),
    );
    oculumAddormentatoRiposiLunghi = max(
      0,
      readIntValue(json['oculumAddormentatoRiposiLunghi']),
    );
    // I salvataggi creati prima dell'azzeramento immediato possono contenere
    // lo stato addormentato con Oculum corrente residuo. Manteniamo tutte le
    // chiavi legacy, ma ripristiniamo l'invariante al caricamento.
    if (oculumAddormentato) {
      currentOculumController.text = '0';
      temporaryOculum = 0;
      temporaryOculumRollsRemaining = 0;
    }
    consumoElevato = readBoolValue(json['consumoElevato']);
    final conditionsRaw = json['conditions'] ?? json['activeConditions'];
    if (conditionsRaw is List) {
      for (final raw in conditionsRaw) {
        if (raw is! Map) continue;
        try {
          final condition = OculumConditionInstance.fromJson(
            Map<String, dynamic>.from(raw),
          );
          final definition = oculumConditionDefinition(condition.conditionType);
          if (definition != null) {
            if (condition.conditionType == 'veleno_putrido' &&
                condition.stacks > 1) {
              condition.stage = max(condition.stage, condition.stacks);
              condition.stacks = 1;
            }
            condition.stage = condition.stage.clamp(1, definition.maxStage);
          }
          activeConditions.add(condition);
        } catch (_) {
          // Un singolo elemento futuro o danneggiato non blocca il vecchio salvataggio.
        }
      }
    }
    final protectionRaw = json['conditionControlProtectionUntilTurn'];
    if (protectionRaw is Map) {
      for (final entry in protectionRaw.entries) {
        final key = '${entry.key}'.trim();
        if (key.isNotEmpty) {
          conditionControlProtectionUntilTurn[key] = max(
            0,
            readIntValue(entry.value),
          );
        }
      }
    }
    final conditionOverridesRaw = json['conditionDefinitionOverrides'];
    if (conditionOverridesRaw is Map) {
      for (final entry in conditionOverridesRaw.entries) {
        final id = '${entry.key}'.trim();
        if (id.isEmpty || entry.value is! Map) continue;
        conditionDefinitionOverrides[id] = Map<String, dynamic>.from(
          entry.value as Map,
        );
      }
    }

    currentHpController.text = '${json['currentHp'] ?? '30'}';
    hpTempController.text = readIntValue(
      json['hpTemp'],
    ).clamp(0, oculumTemporaryHpLimit).toString();
    hpTempBonusConsumati = readIntValue(json['hpTempBonusConsumati']);
    scudoController.text = '${json['scudo'] ?? '0'}';
    scudoBonusConsumati = readIntValue(json['scudoBonusConsumati']);
    scudoCriticoController.text = '${_sheetPersonalCriticalShields(json)}';
    scudoOculumController.text = '${json['scudoOculum'] ?? '0'}';
    scudoOculumMaxController.text = '${json['scudoOculumMax'] ?? '0'}';
    attaccoRapidoController.text = '${json['attaccoRapido'] ?? '0'}';
    cmRapidoController.text = '${json['cmRapido'] ?? '0'}';
    vcRapidoController.text = '${json['vcRapido'] ?? '0'}';
    incomingDamageElement = '${json['incomingDamageElement'] ?? ''}';
    assignableSubtraitPoints = max(
      0,
      readIntValue(json['assignableSubtraitPoints']),
    );
    _SavedResistanceMap.load(
      incomingDamagePresets,
      json['incomingDamagePresets'],
      preset: canonicalDamageModifierName,
    );
    modificatoreDannoSelezionato = 'Normale';
    difesaRapidaController.text = '${json['difesaRapida'] ?? '0'}';
    reazioniController.text = '${json['reazioni'] ?? '1'}';
    reazioniVelociController.text = '${json['reazioniVeloci'] ?? '0'}';
    buffMalusRapidiController.text = '${json['buffMalusRapidi'] ?? ''}';

    rebirthato = readBoolValue(json['rebirthato']);
    if (schedePersonaggio.isNotEmpty &&
        schedaCorrente >= 0 &&
        schedaCorrente < schedePersonaggio.length) {
      schedePersonaggio[schedaCorrente]['trainingBonusUsedSinceLongRest'] =
          readBoolValue(json['trainingBonusUsedSinceLongRest']);
    }
    linguaInglese = readBoolValue(json['linguaInglese']);
    tutorialCompletato = readBoolValue(json['tutorialCompletato']);
    // Restore only the Rito selectors. Existing characters keep their own
    // stats, money, editable story and title until explicit confirmation.
    final runtime = json['planarRuntime'];
    final draft = runtime is Map ? runtime['creationDraft'] : null;
    final savedOrigin = draft is Map ? draft['backgroundId'] : null;
    final origin = runtime is Map ? runtime['creationOrigin'] : null;
    restoreTutorialArt(draft is Map ? draft : null);
    final fate = (draft is Map ? draft['fateId'] : null) ??
        (origin is Map ? origin['fateId'] : null);
    tutorialFateId = oculumStarterFateTitles.any((f) => f.id == fate)
        ? '$fate' : 'avventura';
    final race = (draft is Map ? draft['raceId'] : null) ??
        (origin is Map ? origin['raceId'] : null);
    tutorialRaceId = oculumStarterRaces.any((r) => r.id == race)
        ? '$race'
        : 'mhunan';
    final savedDifficulty = draft is Map ? draft['difficultyId'] : null;
    tutorialBackgroundId = sceltaTutorial(
      oculumStarterBackgrounds,
      '${savedOrigin ?? ''}',
    ).id;
    tutorialDifficultyId = oculumStarterBackgroundBonuses.containsKey(savedDifficulty)
        ? '$savedDifficulty'
        : 'normale';
    homeArtworkChoice =
        oculumHomeArtworkChoices.containsKey(json['homeArtworkChoice'])
        ? '${json['homeArtworkChoice']}'
        : '';
    modalitaDesktop =
        oculumDesktopRequestedAtLaunch ||
        (json.containsKey('modalitaDesktop')
            ? readBoolValue(json['modalitaDesktop'])
            : !kIsWeb && defaultTargetPlatform == TargetPlatform.windows);
    modalitaVeloce = readBoolValue(json['modalitaVeloce']);
    modalitaLeggera = readBoolValue(json['modalitaLeggera']);
    desktopSideMenuOpen =
        oculumDesktopRequestedAtLaunch ||
        (json.containsKey('desktopSideMenuOpen')
            ? readBoolValue(json['desktopSideMenuOpen'])
            : !kIsWeb && defaultTargetPlatform == TargetPlatform.windows);
    backgroundController.text =
        '${json['background'] ?? 'Scrivi qui il passato, lo scopo, i legami, le paure e il destino del personaggio.'}';
    notePersonaggioController.text = '${json['notePersonaggio'] ?? ''}';
    textAttachments.clear();
    final attachmentsRaw = json['textAttachments'];
    if (attachmentsRaw is Map) {
      for (final entry in attachmentsRaw.entries) {
        final key = '${entry.key}'.trim();
        if (key.isEmpty || entry.value is! List) continue;
        final values = <Map<String, dynamic>>[];
        for (final raw in entry.value as List) {
          if (raw is! Map) continue;
          final item = Map<String, dynamic>.from(raw);
          final type = '${item['type'] ?? ''}'.trim();
          final path = '${item['path'] ?? ''}'.trim();
          final url = '${item['url'] ?? ''}'.trim();
          if (type.isEmpty || (path.isEmpty && url.isEmpty)) continue;
          values.add(item);
        }
        if (values.isNotEmpty) textAttachments[key] = values;
      }
    }

    obserController.text = '${json['obser'] ?? '0'}';
    merchantStock = json['merchantStock'] is List
        ? (json['merchantStock'] as List)
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList(growable: true)
        : <Map<String, dynamic>>[];
    merchantStockSessionId = '${json['merchantStockSessionId'] ?? ''}'.trim();
    merchantProfiles = json['merchantProfiles'] is List
        ? (json['merchantProfiles'] as List)
              .whereType<Map>()
              .map((entry) => Map<String, dynamic>.from(entry))
              .toList(growable: true)
        : <Map<String, dynamic>>[];
    merchantActiveProfileId =
        '${json['merchantActiveProfileId'] ?? 'merchant_default'}'.trim();
    merchantHerbalEffects = json['merchantHerbalEffects'] is List
        ? (json['merchantHerbalEffects'] as List)
              .whereType<Map>()
              .map((entry) => Map<String, dynamic>.from(entry))
              .where((entry) => readIntValue(entry['shortRestsRemaining']) > 0)
              .toList(growable: true)
        : <Map<String, dynamic>>[];
    merchantDustPurchasedSinceLongRest = readBoolValue(
      json['merchantDustPurchasedSinceLongRest'],
      fallback: false,
    );
    merchantDustPurchaseCount = readIntValue(
      json['merchantDustPurchaseCount'],
      fallback: merchantDustPurchasedSinceLongRest ? 1 : 0,
    ).clamp(0, 3);
    merchantStockSessionId = merchantStock.isEmpty
        ? ''
        : merchantRuntimeSessionId;
    final activeMerchant = merchantProfiles
        .where((profile) => '${profile['id'] ?? ''}' == merchantActiveProfileId)
        .firstOrNull;
    final activeStock = activeMerchant?['stock'];
    if (activeStock is List && activeStock.isNotEmpty) {
      merchantStock = activeStock
          .whereType<Map>()
          .map((offer) => Map<String, dynamic>.from(offer))
          .toList(growable: true);
      merchantStockSessionId = merchantRuntimeSessionId;
    }
    ascensionDustController.text = '${json['ascensionDust'] ?? '0'}';
    ispirazioniController.text = '${json['ispirazioni'] ?? '0'}';
    superIspirazioniController.text = '${json['superIspirazioni'] ?? '0'}';
    ispirazioniOculumController.text = '${json['ispirazioniOculum'] ?? '0'}';
    // Return a legacy prepaid critical reroll to the sheet's usable balance.
    if (readBoolValue(json.remove('ispirazioneOculumCriticoInAttesa'))) {
      ispirazioniOculumController.text =
          '${leggiNumero(ispirazioniOculumController) + 1}';
      json['ispirazioniOculum'] = ispirazioniOculumController.text;
    }
    final savedDefenseRolls = json['combatDefenseRollIds'];
    combatDefenseRollIds
      ..clear()
      ..addAll(
        savedDefenseRolls is List
            ? savedDefenseRolls.map((value) => '$value')
            : const [
                'riflessi',
                'resistenza',
                'manifestazione_potere',
                'strategia',
              ],
      )
      // Aggiunta compatibile: i salvataggi precedenti conservano le scelte
      // personalizzate e ricevono Strategia come opzione difensiva disponibile.
      ..add('strategia');
    coreMasteryPoints.clear();
    final savedMasteryPoints = json['coreMasteryPoints'];
    if (savedMasteryPoints is Map) {
      for (final key in ['vc', 'cm', 'iniziativa', 'aiuta_compagno']) {
        coreMasteryPoints[key] = max(0, readIntValue(savedMasteryPoints[key]));
      }
    }
    final esperienzaCritica = json['esperienzaCriticaStatistiche'];
    for (final key in esperienzaCriticaStatistiche.keys) {
      esperienzaCriticaStatistiche[key] = esperienzaCritica is Map
          ? max(0, readIntValue(esperienzaCritica[key]))
          : 0;
    }
    karmaController.text = '${json['karma'] ?? '0'}';
    folliaController.text = readIntValue(json['follia']).toString();
    folliaDaMostri = readBoolValue(json['folliaDaMostri']);
    illnessArtSbloccata = readBoolValue(json['illnessArtSbloccata']);
    oculumTiroController.text = readIntValue(
      json['oculumTiroPreparato'],
    ).toString();

    cenereController.text = '${json['cenere'] ?? '0'}';
    sessioniSenzaBisogniController.text =
        '${json['sessioniSenzaBisogni'] ?? '0'}';
    giorniSenzaCiboAcquaController.text =
        '${json['giorniSenzaCiboAcqua'] ?? '0'}';
    oculumCurrentDayController.text =
        '${json['oculumCurrentDay'] ?? json['giornoOculum'] ?? '1'}';
    statoForzaAttivo = '${json['statoForzaAttivo'] ?? ''}';
    statoForzaPronto = readBoolValue(json['statoForzaPronto'], fallback: true);
    statoForzaTiriRimanenti = readIntValue(json['statoForzaTiriRimanenti']);
    nucleoPotenzaBonusDanniPercentuale = readIntValue(
      json['nucleoPotenzaBonusDanniPercentuale'],
    ).clamp(0, 100).toInt();
    nucleoPotenzaIntegritaPersa = max(
      0,
      readIntValue(json['nucleoPotenzaIntegritaPersa']),
    );
    malusTiriOculumPostEsplosione = readIntValue(
      json['malusTiriOculumPostEsplosione'],
    ).clamp(-1, 0).toInt();
    aggiustaNucleoUsato = readBoolValue(json['aggiustaNucleoUsato']);
    aggiustaNucleoInCorso = false;
    notifyAggiustaNucleoDisponibilitaChanged();
    personaggioSvenuto = readBoolValue(json['personaggioSvenuto']);
    sottoStress = readBoolValue(json['sottoStress']);
    sottoStressManuale = readBoolValue(
      json['sottoStressManuale'],
      fallback: sottoStress,
    );
    stressStatConsumptionProgress
      ..clear()
      ..addAll(
        json['stressStatConsumptionProgress'] is Map
            ? <String, int>{
                for (final entry
                    in (json['stressStatConsumptionProgress'] as Map).entries)
                  '${entry.key}': max(0, readIntValue(entry.value)),
              }
            : const <String, int>{},
      );
    cenereSvenimentoUltimoControllo = readIntValue(
      json['cenereSvenimentoUltimoControllo'],
    );
    personaggioCaduto = readBoolValue(json['personaggioCaduto']);
    feriteMorte = readIntValue(json['feriteMorte']).clamp(0, 3).toInt();
    volontaVitale = readIntValue(json['volontaVitale']).clamp(0, 3).toInt();

    tempResilienza = readIntValue(json['tempResilienza']);
    fatePactUsed = readBoolValue(json['fatePactUsed']);
    showPageGuidance = readBoolValue(json['showPageGuidance'], fallback: true);
    referenceOculumFlames = readBoolValue(json['referenceOculumFlames']);
    manualHpMaximumAdjustment = readIntValue(json['manualHpMaximumAdjustment']);
    artSwitchActionDebt = max(0, readIntValue(json['artSwitchActionDebt']));
    artSwitchReactionDebt = max(0, readIntValue(json['artSwitchReactionDebt']));
    realtimeVisibleInitiativeSnapshot =
        json['realtimeVisibleInitiativeSnapshot'] is Map
        ? Map<String, dynamic>.from(json['realtimeVisibleInitiativeSnapshot'])
        : <String, dynamic>{};
    final backgroundMode = '${json['campaignBackgroundMode'] ?? 'vertical'}';
    campaignBackgroundMode = oculumBackgroundModes.containsKey(backgroundMode)
        ? backgroundMode
        : 'vertical';
    encounterPlayerIdentities.clear();
    final identities = json['encounterPlayerIdentities'];
    if (identities is Map) {
      for (final entry in identities.entries) {
        if (entry.value is Map) {
          encounterPlayerIdentities['${entry.key}'] = Map<String, dynamic>.from(
            entry.value,
          );
        }
      }
    }
    consumedFoodBonuses = {
      if (json['consumedFoodBonuses'] is Map)
        for (final entry in (json['consumedFoodBonuses'] as Map).entries)
          '${entry.key}': readIntValue(entry.value),
    };
    progressionSurge = OculumProgressionSurge.fromJson(
      json['progressionSurge'],
    );
    memoryInspiration = OculumMemoryInspiration.fromJson(
      json['memoryInspiration'],
    );
    tempVolonta = readIntValue(json['tempVolonta']);
    tempMateria = readIntValue(json['tempMateria']);
    tempOculum = readIntValue(json['tempOculum']);
    slotMachineRollsEnabled = readBoolValue(json['slotMachineRollsEnabled']);
    slotMachineSuccessChance = readIntValue(
      json['slotMachineSuccessChance'],
      fallback: 50,
    ).clamp(5, 95).toInt();
    slotFortuneUsedThisLongRest = readBoolValue(
      json['slotFortuneUsedThisLongRest'],
    );
    ascensionDustTempResilienza = max(
      0,
      readIntValue(json['ascensionDustTempResilienza']),
    );
    ascensionDustTempVolonta = max(
      0,
      readIntValue(json['ascensionDustTempVolonta']),
    );
    ascensionDustTempMateria = max(
      0,
      readIntValue(json['ascensionDustTempMateria']),
    );
    ascensionDustTempOculum = max(
      0,
      readIntValue(json['ascensionDustTempOculum']),
    );
    ascensionDustUsataOggi = max(
      0,
      readIntValue(json['ascensionDustUsataOggi']),
    );
    ascensionDustCombat = OculumDustCombatBoost.fromJson(
      json['ascensionDustCombat'],
    );
    ascensionDustDropSinceLongRest = readIntValue(
      json['ascensionDustDropSinceLongRest'],
    ).clamp(0, 3);
    ascensionDustPermanentiInAttesa = max(
      0,
      readIntValue(json['ascensionDustPermanentiInAttesa']),
    );
    ascensionDustStatProgress
      ..clear()
      ..addAll(
        json['ascensionDustStatProgress'] is Map
            ? <String, int>{
                for (final entry
                    in (json['ascensionDustStatProgress'] as Map).entries)
                  '${entry.key}': readIntValue(entry.value).clamp(0, 2),
              }
            : const <String, int>{},
      );
    ascensionDustIntegritaMassimaBonus = max(
      0,
      readIntValue(json['ascensionDustIntegritaMassimaBonus']),
    );
    ascensionDustSottotrattiTemporanei
      ..clear()
      ..addAll(
        json['ascensionDustSottotrattiTemporanei'] is Map
            ? <String, int>{
                for (final entry
                    in (json['ascensionDustSottotrattiTemporanei'] as Map)
                        .entries)
                  '${entry.key}': max(0, readIntValue(entry.value)),
              }
            : const <String, int>{},
      );
    playerReportedTurn = max(0, readIntValue(json['playerReportedTurn']));
    automaticAshLastCheckedTurn = max(
      0,
      readIntValue(json['automaticAshLastCheckedTurn']),
    );
    activeStructuredEffects
      ..clear()
      ..addAll(
        ((json['activeStructuredEffects'] is List)
                ? json['activeStructuredEffects'] as List
                : const <dynamic>[])
            .whereType<Map>()
            .map((effect) => Map<String, dynamic>.from(effect))
            .where(oculumShouldRestoreActiveStructuredEffect),
      );
    heroicNursePendingBattleBuff = json['heroicNursePendingBattleBuff'] is Map
        ? Map<String, dynamic>.from(json['heroicNursePendingBattleBuff'] as Map)
        : null;
    schivateOculumConsumate = max(
      0,
      readIntValue(json['schivateOculumConsumate']),
    );
    schivateOculumBonus = max(0, readIntValue(json['schivateOculumBonus']));
    schivateOculumRimosseManualmente = max(
      0,
      readIntValue(json['schivateOculumRimosseManualmente']),
    );
    schivataOculumRiduzionePronta = readIntValue(
      json['schivataOculumRiduzionePronta'],
    );
    schivataOculumEtichettaPronta =
        '${json['schivataOculumEtichettaPronta'] ?? ''}';
    scudoSalvataggioAttivo = readBoolValue(json['scudoSalvataggioAttivo']);
    vantaggioTiroSelezionato = canonicalVantaggioTiroName(
      '${json['vantaggioTiroSelezionato'] ?? 'Normale'}',
    );
    difficoltaTiroController.text = '${json['difficoltaTiro'] ?? '0'}';
    dannoOltreDifesa = readBoolValue(json['dannoOltreDifesa']);
    dannoOltreScudi = readBoolValue(json['dannoOltreScudi']);
    dannoBonusScudoPercentController.text =
        '${json['dannoBonusScudoPercent'] ?? '0'}';
    expMilestoneRegenClaimed = readIntValue(json['expMilestoneRegenClaimed']);
    expHundredRegenRemainder = readIntValue(
      json['expHundredRegenRemainder'],
    ).clamp(0, 99).toInt();

    raccoltaResilienzaSpesa = readIntValue(json['raccoltaResilienzaSpesa']);
    raccoltaVolontaSpesa = readIntValue(json['raccoltaVolontaSpesa']);
    raccoltaMateriaSpesa = readIntValue(json['raccoltaMateriaSpesa']);
    raccoltaOculumSpesa = readIntValue(json['raccoltaOculumSpesa']);
    presaMaterialiBonusTemporaneoGrammi = max(
      0,
      json.containsKey('presaMaterialiBonusTemporaneoGrammi')
          ? readIntValue(json['presaMaterialiBonusTemporaneoGrammi'])
          : readIntValue(json['presaMaterialiBonusTemporaneoMezziKg']) * 500,
    );
    _presaMaterialiLivelli = '';
    _presaMaterialiSpesiGrammi = 0;
    skillActivationSpentResources
      ..clear()
      ..addAll(
        ((json['skillActivationSpentResources'] is Map)
                ? json['skillActivationSpentResources'] as Map
                : const <dynamic, dynamic>{})
            .map<String, Map<String, num>>((key, value) {
              final raw = value is Map ? value : const <dynamic, dynamic>{};
              return MapEntry(
                '$key',
                raw.map<String, num>(
                  (resource, amount) => MapEntry(
                    oculumDynamicFormulaKey('$resource'),
                    max(0, readIntValue(amount)),
                  ),
                ),
              );
            }),
      );

    levelUpDaAssegnare = readIntValue(json['levelUpDaAssegnare']);
    monsterStatPoints = readIntValue(json['monsterStatPoints']);

    final titoliRaw = json['titoli'];
    titoli
      ..clear()
      ..addAll(
        (titoliRaw is List ? titoliRaw : const []).whereType<Map>().map(
          (x) => OculumTitle.fromJson(Map<String, dynamic>.from(x)),
        ),
      );

    final trattiRazzialiRaw = json['trattiRazziali'];
    trattiRazziali
      ..clear()
      ..addAll(
        (trattiRazzialiRaw is List ? trattiRazzialiRaw : const [])
            .whereType<Map>()
            .map((x) => OculumTitle.fromJson(Map<String, dynamic>.from(x))),
      );

    final inventarioRaw = json['inventario'];
    inventario
      ..clear()
      ..addAll(
        (inventarioRaw is List ? inventarioRaw : const []).whereType<Map>().map(
          (x) => InventoryItem.fromJson(Map<String, dynamic>.from(x)),
        ),
      );

    repairConvertedItemTitles();

    personalRecipes
      ..clear()
      ..addAll(
        (((json['personalRecipes'] ?? json['personalForgeRecipes']) is List)
                ? (json['personalRecipes'] ?? json['personalForgeRecipes'])
                      as List
                : const <dynamic>[])
            .whereType<Map>()
            .map(
              (recipe) => OculumRecipe.fromJson(
                Map<String, dynamic>.from(recipe),
              ).copyWith(personal: true),
            ),
      );
    favoriteRecipeIds
      ..clear()
      ..addAll(
        (json['favoriteRecipeIds'] is List
                ? json['favoriteRecipeIds'] as List
                : const <dynamic>[])
            .map((id) => '$id'.trim())
            .where((id) => id.isNotEmpty),
      );
    craftingDemandQuantities
      ..clear()
      ..addAll(
        (json['craftingDemandQuantities'] is Map
                ? Map<String, dynamic>.from(
                    json['craftingDemandQuantities'] as Map,
                  )
                : const <String, dynamic>{})
            .map(
              (id, quantity) => MapEntry(
                id.trim(),
                max(1, readIntValue(quantity, fallback: 1)),
              ),
            )
          ..removeWhere((id, _) => id.isEmpty),
      );
    selectedForgeTemplateId = '${json['selectedForgeTemplateId'] ?? ''}';

    final skillsRaw = json['skills'];
    skills
      ..clear()
      ..addAll(
        (skillsRaw is List ? skillsRaw : const []).whereType<Map>().map(
          (x) => CharacterSkill.fromJson(Map<String, dynamic>.from(x)),
        ),
      );
    if (json['monsterBookSourceId'] == oculumWeldSpiderId &&
        json['weldSpiderBeamGranted'] != true &&
        (skillsRaw == null || skillsRaw is List)) {
      if (!skills.any(
        (skill) => skill.forme.any(
          (form) => form.effettiStrutturati.any(
            (effect) => oculumIsWeldSpiderBeamEffect(effect.id),
          ),
        ),
      )) {
        final spider = monsterBookEntryById(oculumWeldSpiderId);
        if (spider != null) {
          final beam = oculumMonsterBookSkills(
            spider.copyWith(skillIds: const [oculumWeldSpiderBeamSkill]),
          ).firstOrNull;
          if (beam != null) {
            skills.add(beam);
            json['skills'] = [
              if (skillsRaw is List) ...skillsRaw,
              beam.toJson(),
            ];
          }
        }
      }
      json['weldSpiderBeamGranted'] = true;
    }

    final artiRaw = json['arti'];
    arti
      ..clear()
      ..addAll(
        (artiRaw is List ? artiRaw : const []).whereType<Map>().map(
          (x) => CharacterArt.fromJson(Map<String, dynamic>.from(x)),
        ),
      );
    if (json['monsterBookSourceId'] == oculumSoulFighterEliteId &&
        json[_oculumAnymareapGrantField] != true &&
        (artiRaw == null || artiRaw is List)) {
      if (!arti.any(oculumIsAnymareapArt)) {
        final art = oculumAnymareapArt();
        arti.add(art);
        json['arti'] = [if (artiRaw is List) ...artiRaw, art.toJson()];
      }
      json[_oculumAnymareapGrantField] = true;
    }
    // L'import può completare i campi Open e gli slot vuoti del mostro.
    // Aggiorna l'impronta solo se al caricamento coincideva con il Rito.
    final generatedMonsterArt = _previousTutorialArt(
      runtime is Map ? runtime['creationMonsterArt'] : null,
    );
    assicuraArtiBase();
    if (tipoSchedaController.text.toLowerCase().contains('mostro')) {
      for (final art in arti) {
        if (oculumIsAnymareapArt(art)) continue;
        oculumCompleteMonsterOpen(
          art,
          name: nomeController.text,
          level: leggiNumero(livelloController),
          grade: leggiNumero(gradoController),
        );
      }
    }
    ensureArtIntegrityValues();
    syncArtIntegrityNotifiers();
    syncArtSkillLevelNotifiers();
    syncArtUnlockedNotifiers();
    normalizzaOpenAttiveSingole();
    if (generatedMonsterArt != null && runtime is Map) {
      runtime['creationMonsterArt'] = {
        'starterArtIndex': arti.indexOf(generatedMonsterArt),
        'starterArtSignature': oculumRealtimeSheetContentSignature(
          generatedMonsterArt.toJson(),
        ),
      };
    }

    final diarioRaw = json['diarioPagine'];
    diarioPagine
      ..clear()
      ..addAll((diarioRaw is List ? diarioRaw : const []).map((x) => '$x'));

    final journalRaw = json['journalEntries'];
    diaryRoleLedger = DiaryRoleLedger.fromJson(json['diaryEntityRoles']);
    diaryKnowledgeSync.mergeFrom(
      DiaryKnowledgeSync.fromJson(json['diaryKnowledgeSync']),
    );
    diarySuggestionCacheKey = '';
    journalEntries
      ..clear()
      ..addAll(
        (journalRaw is List ? journalRaw : const []).whereType<Map>().map(
          (x) => JournalEntry.fromJson(Map<String, dynamic>.from(x)),
        ),
      );
    assicuraDatabaseDiariCompleto();
    statGemOverflow.clear();
    final savedGemOverflow = json['statGemOverflow'];
    if (savedGemOverflow is Map) {
      for (final key in oculumStatGemNames.keys) {
        statGemOverflow[key] = max(0, readIntValue(savedGemOverflow[key]));
      }
    }
    appliedTutorialSubtraitPoints.clear();
    final allocation = json['tutorialSubtraitAllocation'];
    if (allocation is Map) {
      for (final entry in allocation.entries) {
        appliedTutorialSubtraitPoints['${entry.key}'] = readIntValue(
          entry.value,
        );
      }
    }
    tutorialSubtraitPoints
      ..clear()
      ..addAll(appliedTutorialSubtraitPoints);
    tutorialMonsterOrigin = '${json['tutorialMonsterOrigin'] ?? 'fato'}';
    if (!const [
      'fato',
      'chaos',
      'oblio',
      'errante',
    ].contains(tutorialMonsterOrigin)) {
      tutorialMonsterOrigin = 'fato';
    }

    final draftRaw = json['draftNotes'];
    draftNotes
      ..clear()
      ..addAll(
        (draftRaw is List ? draftRaw : const []).whereType<Map>().map(
          (x) => DraftNote.fromJson(Map<String, dynamic>.from(x)),
        ),
      );

    final hiddenEyeRaw = json['hiddenEyeStats'];
    hiddenEyeStats
      ..clear()
      ..addAll(
        (hiddenEyeRaw is List ? hiddenEyeRaw : const []).whereType<Map>().map(
          (x) => HiddenEyeStat.fromJson(Map<String, dynamic>.from(x)),
        ),
      );
    ensureHiddenEyeDefaults();

    levelMilestoneClaims
      ..clear()
      ..addAll((json['levelMilestoneClaims'] as List? ?? []).map(readIntValue));
    levelMilestoneReserve = max(0, readIntValue(json['levelMilestoneReserve']));
    fateArtSlotMilestones
      ..clear()
      ..addAll(
        (json['fateArtSlotMilestones'] as List? ?? [])
            .map(readIntValue)
            .where((i) => i >= 0 && i < 3),
      );
    chainedFateCompletedIds
      ..clear()
      ..addAll(
        (json['chainedFateCompletedIds'] as List? ?? []).whereType<String>(),
      );
    final reputationsRaw = json['reputations'];
    reputationsManuallyCleared =
        readBoolValue(json['reputationsManuallyCleared']) ||
        (json.containsKey('reputations') &&
            reputationsRaw is List &&
            reputationsRaw.isEmpty);
    reputations
      ..clear()
      ..addAll(
        (reputationsRaw is List ? reputationsRaw : const [])
            .whereType<Map>()
            .map((x) => ReputationEntry.fromJson(Map<String, dynamic>.from(x)))
            .where((entry) => entry.cityName.trim().isNotEmpty),
      );
    reputationFolders
      ..clear()
      ..addAll(
        oculumReputationFolderAncestors([
          if (json['reputationFolders'] is List)
            ...List<String>.from(
              (json['reputationFolders'] as List).whereType<String>(),
            ),
          ...reputations.map((entry) => entry.folder),
        ]),
      );
    ensureReputationDefaults();

    campaignDifficulty = '${json['campaignDifficulty'] ?? 'normale'}';
    if (!{
      'oculum',
      'difficile',
      'medio',
      'facile',
      'normale',
    }.contains(campaignDifficulty)) {
      campaignDifficulty = 'normale';
    }
    fortuna = readIntValue(json['fortuna']);
    proponiFortunaDopoTiro = readBoolValue(json['proponiFortunaDopoTiro']);
    scannerRiposiLunghi = readIntValue(json['scannerRiposiLunghi']).clamp(0, 3);
    fateTokens = readIntValue(json['fateTokens']);
    userGuiScale = readDoubleValue(
      json['userGuiScale'],
      fallback: 1.0,
    ).clamp(0.82, 1.18).toDouble();
    diarioRewardClaimedCount = readIntValue(json['diarioRewardClaimedCount']);
    campaignDifficultyStarterClaimed = readBoolValue(
      json['campaignDifficultyStarterClaimed'],
    );
    easyDifficultyShieldClaimed = readBoolValue(
      json['easyDifficultyShieldClaimed'],
    );

    final logRaw = json['logEventi'];
    logEventi
      ..clear()
      ..addAll((logRaw is List ? logRaw : const []).map((x) => '$x'));

    primaryColor = Color(
      readIntValue(
        json['primaryColor'],
        fallback: _OculumHomePageState.defaultPrimaryColor.toARGB32(),
      ),
    );
    secondaryColor = Color(
      readIntValue(
        json['secondaryColor'],
        fallback: _OculumHomePageState.defaultSecondaryColor.toARGB32(),
      ),
    );
    tertiaryColor = Color(
      readIntValue(
        json['tertiaryColor'],
        fallback: _OculumHomePageState.defaultTertiaryColor.toARGB32(),
      ),
    );
    eyeUtilityColor = Color(
      readIntValue(
        json['eyeUtilityColor'],
        fallback: _OculumHomePageState.defaultEyeUtilityColor.toARGB32(),
      ),
    );
    backgroundTopColor = Color(
      readIntValue(
        json['backgroundTopColor'],
        fallback: _OculumHomePageState.defaultBackgroundTopColor.toARGB32(),
      ),
    );
    backgroundMidColor = Color(
      readIntValue(
        json['backgroundMidColor'],
        fallback: _OculumHomePageState.defaultBackgroundMidColor.toARGB32(),
      ),
    );
    backgroundBottomColor = Color(
      readIntValue(
        json['backgroundBottomColor'],
        fallback: _OculumHomePageState.defaultBackgroundBottomColor.toARGB32(),
      ),
    );
    eyePupilGlowColor = Color(
      readIntValue(
        json['eyePupilGlowColor'],
        fallback: _OculumHomePageState.defaultEyePupilGlowColor.toARGB32(),
      ),
    );
    colorPresetSelezionato = '${json['colorPreset'] ?? 'custom'}';
    if (colorPresetSelezionato.trim().isEmpty ||
        !colorPresets.any((preset) => preset.id == colorPresetSelezionato)) {
      colorPresetSelezionato = 'custom';
    }
    normalizzaContrastoTemaAttivo();
    colorDecorationPresetId = '${json['colorDecorationPresetId'] ?? 'none'}';
    if (colorDecorationPresetId != 'none' &&
        (colorDecorationPresetId == 'custom' ||
            colorDecorationPresetId.trim().isEmpty ||
            !colorPresets.any(
              (preset) => preset.id == colorDecorationPresetId,
            ))) {
      colorDecorationPresetId = 'classic_reliquary';
    }
    colorGuiPresetId = '${json['colorGuiPresetId'] ?? colorDecorationPresetId}';
    if (colorGuiPresetId == 'custom' ||
        colorGuiPresetId.trim().isEmpty ||
        (!isBuiltInGuiModeId(colorGuiPresetId) &&
            !colorPresets.any((preset) => preset.id == colorGuiPresetId))) {
      colorGuiPresetId = colorDecorationPresetId == 'none'
          ? 'classic_reliquary'
          : colorDecorationPresetId;
    }
    themeDecorationOpacityScale = readDoubleValue(
      json['themeDecorationOpacityScale'],
      fallback: 1.0,
    ).clamp(0.25, 2.5).toDouble();
    themeDecorationGlowScale = readDoubleValue(
      json['themeDecorationGlowScale'],
      fallback: 1.0,
    ).clamp(0.0, 2.5).toDouble();
    themeDecorationIntensityScale = readDoubleValue(
      json['themeDecorationIntensityScale'],
      fallback: 1.0,
    ).clamp(0.35, 2.5).toDouble();
    final unlockedThemesRaw = json['unlockedColorThemeIds'];
    unlockedColorThemeIds
      ..clear()
      ..add('classic_reliquary')
      ..addAll(
        (unlockedThemesRaw is List ? unlockedThemesRaw : const [])
            .map((id) => '$id')
            .where((id) => colorPresets.any((preset) => preset.id == id)),
      );
    ensureSecretThemeUnlocks();

    elementColorOverrides
      ..clear()
      ..addAll(
        (json['elementColorOverrides'] is Map)
            ? Map<String, int>.from(
                (json['elementColorOverrides'] as Map).map(
                  (key, value) => MapEntry('$key', readIntValue(value)),
                ),
              )
            : <String, int>{},
      );
    final customDamageTypesRaw = json['customDamageTypes'];
    customDamageTypes
      ..clear()
      ..addAll(
        (customDamageTypesRaw is List ? customDamageTypesRaw : const [])
            .map((x) => cleanUiText('$x').trim())
            .where((x) => x.isNotEmpty),
      );
    oculumStatFormulaColor = Color(
      readIntValue(
        json['oculumStatFormulaColor'],
        fallback: const Color(0xFF8B5CF6).toARGB32(),
      ),
    );

    filtroPrimario = '${json['filtroPrimario'] ?? 'Tutti'}';
    filtroSecondario = '${json['filtroSecondario'] ?? 'Tutti'}';
    filtroTerziario = '${json['filtroTerziario'] ?? 'Tutti'}';
    filtroExtraOcchio = '${json['filtroExtraOcchio'] ?? 'Tutti'}';
    filtroAmbiente = '${json['filtroAmbiente'] ?? 'Tutti'}';

    usaBarraVita = readBoolValue(json['usaBarraVita'], fallback: true);
    stileBarraVita = '${json['stileBarraVita'] ?? 'base_dinamica'}';
    stileCarattereApp = '${json['stileCarattereApp'] ?? 'leggibile'}';
    temiOldSchool = readBoolValue(json['temiOldSchool']);
    nuovoDesignOculum = '${json['nuovoDesignOculum'] ?? 'cattedrale'}';
    mostraDannoCuraScheda = readBoolValue(
      json['mostraDannoCuraScheda'],
      fallback: true,
    );
    mostraSempreColpito = readBoolValue(json['mostraSempreColpito']);
    mostraStrumentiManualeRapidi = readBoolValue(
      json['mostraStrumentiManualeRapidi'],
      fallback: true,
    );
    mostraBorsaCompatta = readBoolValue(
      json['mostraBorsaCompatta'],
      fallback: true,
    );
    mostraPartyScheda = readBoolValue(
      json['mostraPartyScheda'],
      fallback: true,
    );
    mostraTastiRapidiIndice = readBoolValue(
      json['mostraTastiRapidiIndice'],
      fallback: true,
    );
    mostraValoriEditabiliScheda = readBoolValue(
      json['mostraValoriEditabiliScheda'],
      fallback: true,
    );
    scalaExpAutomatica = readBoolValue(
      json['scalaExpAutomatica'],
      fallback: true,
    );
    sottraiStatsDaExpAggiunta = readBoolValue(
      json['sottraiStatsDaExpAggiunta'],
      fallback: true,
    );
    mostraSempreScudoOculum = readBoolValue(json['mostraSempreScudoOculum']);
    coMasterCanSetCoMaster = readBoolValue(json['coMasterCanSetCoMaster']);
    coMasterCanEditSheets = readBoolValue(json['coMasterCanEditSheets']);
    masterKickRequiresConfirmation = readBoolValue(
      json['masterKickRequiresConfirmation'],
      fallback: masterKickRequiresConfirmation,
    );
    masterEnemyFullSheetVisibility = readBoolValue(
      json['masterEnemyFullSheetVisibility'],
    );
    masterPublicDiceVisible = readBoolValue(json['masterPublicDiceVisible']);
    masterAskPublicDiceConfirmation = readBoolValue(
      json['masterAskPublicDiceConfirmation'],
      fallback: true,
    );
    relayAutoReconnect = readBoolValue(
      json['relayAutoReconnect'],
      fallback: true,
    );
    relayServerController.text = '${json['relayServerUrl'] ?? ''}';
    relayRoomController.text = '${json['relayRoomCode'] ?? ''}';
    relayRoomCode = relayRoomController.text.trim().toUpperCase();

    fonteExpSelezionata = '${json['fonteExpSelezionata'] ?? 'normale'}';
    if (!['normale', 'miniboss', 'boss'].contains(fonteExpSelezionata)) {
      fonteExpSelezionata = 'normale';
    }
    enemyGradeExpController.text =
        '${json['enemyGradeExp'] ?? gradoController.text}';
    dannoSubitoPercentController.text =
        '${json['dannoSubitoPercentuale'] ?? ''}';
    _SavedResistanceMap.load(
      dannoSubitoPercentPerTipo,
      json['dannoSubitoPercentualePerTipo'],
      legacy: json['dannoSubitoPercentuale'],
    );

    final imageRaw = '${json['immaginePersonaggioBase64'] ?? ''}';
    portraitShowEyeBehind = readBoolValue(
      json['portraitShowEyeBehind'],
      fallback: true,
    );
    final savedPortraitEyeRole = '${json['portraitEyeRole'] ?? ''}';
    portraitEyeRole = diaryEyeChoices.containsKey(savedPortraitEyeRole)
        ? savedPortraitEyeRole
        : '';
    if (imageRaw.isNotEmpty) {
      immaginePersonaggio = decodedBase64ImageCached(imageRaw);
    } else {
      immaginePersonaggio = null;
    }

    final partyRaw = json['partyMembri'];
    partyMembri
      ..clear()
      ..addAll(
        (partyRaw is List ? partyRaw : const []).whereType<Map>().map(
          (x) => Map<String, dynamic>.from(x),
        ),
      );

    assicuraTagSchede();

    syncCurrentStatsToMax(
      resetResilienzaToMax: !hasCurrentResilienza,
      resetVolontaToMax: !hasCurrentVolonta,
      resetMateriaToMax: !hasCurrentMateria,
      resetOculumToMax: !hasCurrentOculum,
    );
    restoreTemporaryOculumState(json);
    syncVisibleCurrentStatEditors();
    ensureSlimeForm(json, loading: true);

    // Ogni scheda possiede dati e cache indipendenti. Senza questa
    // sincronizzazione un cambio scheda poteva riutilizzare formule, riepiloghi
    // e valori derivati calcolati per la scheda precedente.
    invalidateDerivedDataCaches(notifyHiddenEyeCards: false);
    clearNormalShieldBreakPenaltyIfProtected();
    _restoreGathering(json);
    notifyExperienceChanged();
    notifyOculumResourceChanged();
    recipesRevision.value++;
  }

  String get _backupSaveKey1 => '${_OculumHomePageState.saveKey}_backup_1';
  String get _backupSaveKey2 => '${_OculumHomePageState.saveKey}_backup_2';
  String get _backupSaveKey3 => '${_OculumHomePageState.saveKey}_backup_3';
  String get _verifiedSaveKey => '${_OculumHomePageState.saveKey}_verified';
  String get _pendingSaveKey => '${_OculumHomePageState.saveKey}_pending';
  String get _diaryArchiveSaveKey =>
      '${_OculumHomePageState.saveKey}_diary_archive_v1';
  String get _diaryArchiveCurrentDiarySignatureKey =>
      '${_diaryArchiveSaveKey}_current_diary_sig_v1';

  String _saveBlobSignatureKey(String key) => '${key}_sample_sig_v1';

  Future<SharedPreferences> _prefs() {
    sharedPreferencesFuture ??= SharedPreferences.getInstance();
    return sharedPreferencesFuture!;
  }

  Future<Directory> _saveBlobDirectory() {
    saveBlobDirectoryFuture ??= () async {
      final fixturePath = oculumPerformanceSaveFixtureDirectory.trim();
      if (oculumPerformanceHarness && fixturePath.isNotEmpty) {
        final fixtureDirectory = Directory(fixturePath);
        await fixtureDirectory.create(recursive: true);
        return fixtureDirectory;
      }
      final root = oculumPerformanceHarness
          ? await getTemporaryDirectory()
          : await getApplicationSupportDirectory();
      final suffix = oculumPerformanceHarness
          ? '_profile_$pid'
          : oculumProfileFileSuffix;
      final directory = Directory(
        '${root.path}${Platform.pathSeparator}oculum_save_blobs$suffix',
      );
      await directory.create(recursive: true);
      return directory;
    }();
    return saveBlobDirectoryFuture!;
  }

  String _saveBlobFileName(String key) {
    final encoded = base64Url.encode(utf8.encode(key));
    return encoded.replaceAll('=', '');
  }

  Future<File> _saveBlobFileForKey(String key) async {
    final directory = await _saveBlobDirectory();
    return File(
      '${directory.path}${Platform.pathSeparator}${_saveBlobFileName(key)}.json',
    );
  }

  Future<bool> _writeFileAtomically(File file, String value) async {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final randomBits = Random().nextInt(1 << 32);
    final tempFile = File('${file.path}.tmp_${stamp}_$randomBits');
    var replaced = false;
    try {
      await tempFile.parent.create(recursive: true);
      await tempFile.writeAsString(value, flush: true);
      if (await tempFile.readAsString() != value) return false;
      // Replace in the same directory so readers always have a primary file.
      await oculumRetrySaveFileLock(() => tempFile.rename(file.path));
      replaced = true;
      return true;
    } on FileSystemException catch (error) {
      debugPrint('File save replacement failed for ${file.path}: $error');
      return false;
    } finally {
      if (!replaced) {
        try {
          await tempFile.delete();
        } on FileSystemException {
          // The primary and older recovery copies are kept intact.
        }
      }
    }
  }

  Future<String?> _readSaveBlobSignature(
    SharedPreferences prefs,
    String key,
  ) async {
    final cached = prefs.getString(_saveBlobSignatureKey(key));
    if (cached != null && cached.isNotEmpty) return cached;

    final raw = await _readSaveBlob(prefs, key);
    if (raw == null || raw.isEmpty) return null;

    final signature = _oculumRawSampleSignature(raw);
    await prefs.setString(_saveBlobSignatureKey(key), signature);
    return signature;
  }

  Future<void> _writeSaveBlobSignature(
    SharedPreferences prefs,
    String key,
    String value,
  ) async {
    await prefs.setString(
      _saveBlobSignatureKey(key),
      _oculumRawSampleSignature(value),
    );
  }

  Future<String?> _readSaveBlobFileOnly(
    String key, {
    bool interruptedBackup = false,
    bool reportFailure = false,
  }) async {
    if (kIsWeb) return null;
    try {
      final primary = await _saveBlobFileForKey(key);
      final file = interruptedBackup ? File('${primary.path}.bak') : primary;
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      return raw.isEmpty ? null : raw;
    } catch (error) {
      if (reportFailure) rethrow;
      debugPrint('Fast file save read skipped for $key: $error');
      return null;
    }
  }

  Future<bool> _diaryArchiveCoversCurrentData(
    SharedPreferences prefs,
    Map<String, dynamic> currentData,
  ) async {
    final currentDiarySignature = firmaDiarioSalvataggio(currentData);
    final cachedSignature = prefs.getString(
      _diaryArchiveCurrentDiarySignatureKey,
    );
    if (cachedSignature != null) {
      return cachedSignature == currentDiarySignature;
    }

    // Compatibilita con gli archivi creati prima del metadato rapido. Questo
    // ramo viene eseguito una sola volta; dai caricamenti successivi basta
    // confrontare la piccola firma dei soli diari, senza leggere e decodificare
    // l'intero archivio.
    final archiveRaw = await _readSaveBlob(prefs, _diaryArchiveSaveKey);
    if (archiveRaw == null || archiveRaw.isEmpty) return false;
    try {
      final archive = await _decodeDiaryArchive(archiveRaw);
      final archivedSignature = '${archive['currentDiarySignature'] ?? ''}';
      if (archivedSignature.isEmpty) return false;
      await prefs.setString(
        _diaryArchiveCurrentDiarySignatureKey,
        archivedSignature,
      );
      return archivedSignature == currentDiarySignature;
    } catch (_) {
      return false;
    }
  }

  Future<String?> _readSaveBlob(SharedPreferences prefs, String key) async {
    if (!kIsWeb) {
      try {
        final file = await _saveBlobFileForKey(key);
        if (await file.exists()) {
          final raw = await file.readAsString();
          if (raw.isNotEmpty) return raw;
        }
      } catch (error) {
        debugPrint('File save read fallback for $key: $error');
      }
    }

    if (kIsWeb) {
      try {
        final indexed = await oculumWebSaveRead(key);
        if (indexed != null && indexed.isNotEmpty) return indexed;
      } catch (error) {
        debugPrint('IndexedDB read fallback for $key: $error');
      }
    }

    final legacy = prefs.getString(key);
    if (!kIsWeb && legacy != null && legacy.isNotEmpty) {
      try {
        final file = await _saveBlobFileForKey(key);
        await _writeFileAtomically(file, legacy);
      } catch (error) {
        debugPrint('Legacy save mirror write skipped for $key: $error');
      }
    }
    return legacy;
  }

  Future<bool> _archiveLegacyPreferenceMirror(
    SharedPreferences prefs,
    String key,
  ) async {
    final legacy = prefs.getString(key);
    if (legacy == null) return true;
    var archive = await _saveBlobFileForKey('${key}_legacy_preferences');
    if (await archive.exists() && await archive.readAsString() != legacy) {
      archive = await _saveBlobFileForKey(
        '${key}_legacy_preferences_${DateTime.now().microsecondsSinceEpoch}',
      );
    }
    if (!await archive.exists() &&
        !await _writeFileAtomically(archive, legacy)) {
      return false;
    }
    return prefs.remove(key);
  }

  Future<void> _migrateMatchingLargePreferenceMirrors(
    SharedPreferences prefs,
  ) async {
    if (kIsWeb) return;
    for (final key in [
      _OculumHomePageState.saveKey,
      _verifiedSaveKey,
      _pendingSaveKey,
      _backupSaveKey1,
      _backupSaveKey2,
      _backupSaveKey3,
      _diaryArchiveSaveKey,
    ]) {
      final legacy = prefs.getString(key);
      if (legacy == null || legacy.length < 1024 * 1024) continue;
      final file = await _saveBlobFileForKey(key);
      if (await file.exists() && await file.readAsString() == legacy) {
        await _archiveLegacyPreferenceMirror(prefs, key);
      }
      await Future<void>.delayed(Duration.zero);
    }
  }

  Future<bool> _writeSaveBlob(
    SharedPreferences prefs,
    String key,
    String value,
  ) async {
    var wroteFile = false;
    if (!kIsWeb) {
      try {
        final file = await _saveBlobFileForKey(key);
        wroteFile = await _writeFileAtomically(file, value);
      } catch (error) {
        debugPrint('File save write fallback for $key: $error');
      }
    }

    if (kIsWeb) {
      try {
        if (await oculumWebSaveWrite(key, value)) return true;
      } catch (error) {
        debugPrint('IndexedDB write fallback for $key: $error');
      }
    }

    // Large portraits belong in the existing protected blob store. Mirroring
    // them in preferences makes each small preference update re-encode the
    // entire campaign on desktop. Keep the previous mirror recoverable before
    // removing it, and retain the legacy fallback if the file write failed.
    if (wroteFile && value.length >= 1024 * 1024) {
      if (!await _archiveLegacyPreferenceMirror(prefs, key)) return true;
      await _writeSaveBlobSignature(prefs, key, value);
      return true;
    }
    final legacySaved = await prefs.setString(key, value);
    final saved = wroteFile || legacySaved;
    if (saved) {
      await _writeSaveBlobSignature(prefs, key, value);
    }
    return saved;
  }

  Future<bool> _removeSaveBlob(SharedPreferences prefs, String key) async {
    var indexedRemoved = false;
    var fileRemoved = false;

    if (!kIsWeb) {
      try {
        final file = await _saveBlobFileForKey(key);
        if (await file.exists()) {
          await oculumRetrySaveFileLock(() => file.delete());
          fileRemoved = true;
        }
        final backup = File('${file.path}.bak');
        if (await backup.exists()) {
          await oculumRetrySaveFileLock(() => backup.delete());
          fileRemoved = true;
        }
      } catch (error) {
        debugPrint('File save delete fallback for $key: $error');
      }
    }

    if (kIsWeb) {
      try {
        indexedRemoved = await oculumWebSaveDelete(key);
      } catch (error) {
        debugPrint('IndexedDB delete fallback for $key: $error');
      }
    }
    final legacyRemoved = await prefs.remove(key);
    await prefs.remove(_saveBlobSignatureKey(key));
    return fileRemoved || indexedRemoved || legacyRemoved;
  }

  Set<String> get _knownTopLevelSaveKeys => const <String>{
    _emptyAfterDeletionKey,
    'saveVersion',
    'saveRevision',
    'savedAt',
    'multiScheda',
    'schedaCorrente',
    'schedePersonaggio',
    'activeCampaignId',
    'campaigns',
    'monsterBookPartyDiscoveries',
    'partyChestCampaigns',
    'oculumFriends',
    'oculumFriendRequests',
    'oculumSentFriendRequests',
    'blockedOculumFriends',
    'oculumUsername',
    'masterKickRequiresConfirmation',
    'masterEnemyFullSheetVisibility',
    'masterPublicDiceVisible',
    'masterAskPublicDiceConfirmation',
    'personalMarketScopes',
    'personalMarketPending',
    'privateMasterMarkets',
    'personalMarketLocalOrbArgb',
    'realtimeName',
  };

  void _memorizzaCampiTopLevelSconosciuti(Map<String, dynamic> data) {
    extraTopLevelSaveFields
      ..clear()
      ..addAll(
        Map<String, dynamic>.fromEntries(
          data.entries.where(
            (entry) => !_knownTopLevelSaveKeys.contains(entry.key),
          ),
        ),
      );
  }

  void _restorePartyKnowledgeFromSave(Map<String, dynamic> data) {
    for (final pair in [
      (monsterBookPartyDiscoveries, 'monsterBookPartyDiscoveries'),
      (partyChestCampaigns, 'partyChestCampaigns'),
    ]) {
      pair.$1.clear();
      final raw = data[pair.$2];
      if (raw is Map) {
        for (final entry in raw.entries) {
          if (entry.value is Map) {
            // Preserve legacy/custom IDs and all saved fields verbatim.
            pair.$1['${entry.key}'] =
                oculumCopyJsonTree(entry.value) as Map<String, dynamic>;
          }
        }
      }
    }
  }

  List<Map<String, dynamic>> _sheetsFromSaveData(Map<String, dynamic> data) {
    final sheets = <Map<String, dynamic>>[];

    void addSheets(dynamic value) {
      if (value is! List) return;
      for (final entry in value) {
        if (entry is Map) {
          sheets.add(Map<String, dynamic>.from(entry));
        }
      }
    }

    // Before multiScheda a save was the sheet itself. Match that shape,
    // never stray fields retained at the root of a later campaign save.
    if (!data.containsKey('campaigns') &&
        !data.containsKey('schedePersonaggio') &&
        data['multiScheda'] != true &&
        data['oculumBackup'] != true &&
        data['nome'] is String &&
        (data['tipoScheda'] is String ||
            data['sheetTag'] is String ||
            (data.containsKey('resilienza') && data.containsKey('oculum')))) {
      sheets.add(data);
    }
    addSheets(data['schedePersonaggio']);

    final campaigns = data['campaigns'];
    if (campaigns is List) {
      for (final campaign in campaigns.whereType<Map>()) {
        addSheets(campaign['schedePersonaggio']);
      }
    }

    return sheets;
  }

  bool _sheetLooksMeaningful(Map<String, dynamic> sheet) {
    final name = '${sheet['nome'] ?? ''}'.trim();
    if (name.isNotEmpty && name != '???') return true;

    final type = '${sheet['tipoScheda'] ?? ''}'.trim();
    if (type.isNotEmpty && type != 'Personaggio') return true;

    for (final key in const <String>[
      'livello',
      'grado',
      'exp',
      'obser',
      'ascensionDust',
      'ispirazioni',
      'superIspirazioni',
      'ispirazioniOculum',
      'karma',
    ]) {
      if (readIntValue(sheet[key]) != 0) return true;
    }

    for (final key in const <String>[
      'titoli',
      'inventario',
      'skills',
      'diarioPagine',
      'logEventi',
      'partyMembri',
    ]) {
      final value = sheet[key];
      if (value is List && value.isNotEmpty) return true;
    }

    final background = '${sheet['background'] ?? ''}'.trim();
    if (background.isNotEmpty &&
        background !=
            'Scrivi qui il passato, lo scopo, i legami, le paure e il destino del personaggio.') {
      return true;
    }

    if ('${sheet['notePersonaggio'] ?? ''}'.trim().isNotEmpty) return true;
    if ('${sheet['immaginePersonaggioBase64'] ?? ''}'.trim().isNotEmpty) {
      return true;
    }

    return false;
  }

  Future<Map<String, dynamic>> _decodeOculumJsonMap(String raw) {
    if (raw.length < 128 * 1024) {
      return Future<Map<String, dynamic>>.value(
        _decodeOculumJsonMapInWorker(raw),
      );
    }
    return compute(_decodeOculumJsonMapInWorker, raw);
  }

  Future<String> _encodeOculumJsonMap(Map<String, dynamic> data) {
    return compute(_encodeOculumJsonMapInWorker, data);
  }

  Future<bool> _rawLooksLikeMeaningfulSave(String? raw) async {
    if (raw == null || raw.trim().isEmpty) return false;
    if (identical(raw, ultimoRawSalvataggioConfermato)) return true;

    try {
      final decoded = await _decodeOculumJsonMap(raw);
      final meaningful =
          _saveDataLooksMeaningful(decoded) || _isConfirmedEmptyStore(decoded);
      if (meaningful) ultimoRawSalvataggioConfermato = raw;
      return meaningful;
    } catch (_) {
      // Anche un JSON non leggibile non va cancellato automaticamente.
      // Potrebbe essere un salvataggio vecchio o parzialmente corrotto da recuperare.
      return true;
    }
  }

  // Master-only campaigns can have real progress before the first sheet.
  // Empty slots, five default encounters, round 0/1 and day 1 are scaffolding.
  bool _campaignHasSavedProgress(Map campaign) {
    bool text(Object? value) => value is String && value.trim().isNotEmpty;
    bool texts(Object? value) => value is List && value.any(text);
    Iterable<Map> rows(Object? value) =>
        value is List ? value.whereType<Map>() : const <Map>[];
    bool records(Object? value) => rows(value).any((row) => row.isNotEmpty);

    if (text(campaign['masterSessionNotes']) ||
        text(campaign['mapNotes']) ||
        rows(campaign['storySessionNotes']).any(
          (note) =>
              text(note['message'] ?? note['text']) || texts(note['images']),
        ) ||
        rows(campaign['sheetSidebarFolders']).any((f) => text(f['name'])) ||
        records(campaign['masterInitiativeTokens']) ||
        readIntValue(campaign['masterInitiativeRound']) > 1) {
      return true;
    }
    for (final group in rows(campaign['masterInitiativeGroups'])) {
      if (records(group['tokens']) ||
          records(group['rewards']) ||
          readIntValue(group['round']) > 1 ||
          group['fightStarted'] == true ||
          isMasterOnlyDraft(group)) {
        return true;
      }
    }

    final clock = campaign['worldClock'];
    if (clock is! Map) return false;
    final visits = clock['merchantVisits'];
    return readIntValue(clock['seconds']) > 0 ||
        readIntValue(clock['revision']) > 0 ||
        readIntValue(clock['calendarOriginDay']) > 1 ||
        readIntValue(clock['travelChecks']) > 0 ||
        readIntValue(clock['travelRemainder']) > 0 ||
        records(clock['events']) ||
        records(clock['checks']) ||
        records(clock['rests']) ||
        records(clock['restGrants']) ||
        texts(clock['receipts']) ||
        (visits is Map && visits.isNotEmpty);
  }

  bool _saveDataLooksMeaningful(Map<String, dynamic> data) {
    final sheets = _sheetsFromSaveData(data);
    if (sheets.any(_sheetLooksMeaningful)) return true;

    final campaigns = data['campaigns'];
    if (campaigns is List &&
        (campaigns.length > 1 ||
            campaigns.whereType<Map>().any(_campaignHasSavedProgress))) {
      return true;
    }
    if ((campaigns == null || campaigns is List && campaigns.isEmpty) &&
        data['multiScheda'] == true &&
        data['schedePersonaggio'] is List &&
        _campaignHasSavedProgress(data)) {
      return true;
    }

    for (final key in const <String>[
      'oculumFriends',
      'oculumFriendRequests',
      'oculumSentFriendRequests',
      'blockedOculumFriends',
    ]) {
      final value = data[key];
      if (value is List && value.isNotEmpty) return true;
    }

    return false;
  }

  String _normalizeDiaryKey(String value) {
    return cleanUiText(
      value,
    ).trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }

  String _normalizeDiaryPage(String value) {
    return cleanUiText(value)
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  bool _diaryPageLooksPlaceholder(String page) {
    final normalized = _normalizeDiaryPage(page);
    if (normalized.isEmpty) return true;
    if (normalized == 'vuota' || normalized == 'empty') return true;
    return RegExp(
      r'^pagina\s+\d+\s*-\s*scrivi qui memoria',
    ).hasMatch(normalized);
  }

  List<String> _diaryPagesFromSheet(Map<String, dynamic> sheet) {
    final raw = sheet['diarioPagine'];
    if (raw is! List) return <String>[];
    return raw.map((x) => '$x').toList();
  }

  List<String> _diarySheetArchiveKeys(
    Map<String, dynamic> sheet,
    int index, {
    String? campaignId,
  }) {
    final keys = <String>[];
    final seen = <String>{};

    void addKey(String key) {
      final clean = key.trim();
      if (clean.isEmpty || !seen.add(clean)) return;
      keys.add(clean);
    }

    final prefix = campaignId == null || campaignId.trim().isEmpty
        ? 'global'
        : 'campaign:${_normalizeDiaryKey(campaignId)}';

    for (final key in const <String>['sheetTag', 'id']) {
      final value = _normalizeDiaryKey('${sheet[key] ?? ''}');
      if (value.isNotEmpty && value != '---') {
        addKey('$prefix/$key:$value');
        addKey('$key:$value');
      }
    }

    final name = _normalizeDiaryKey('${sheet['nome'] ?? ''}');
    final type = _normalizeDiaryKey('${sheet['tipoScheda'] ?? ''}');
    if (name.isNotEmpty && name != '???') {
      addKey('$prefix/name:$type/$name');
      addKey('name:$type/$name');
    }

    addKey('$prefix/index:$index');
    return keys;
  }

  Map<String, dynamic> _emptyDiaryArchive() {
    return <String, dynamic>{
      'version': 1,
      'updatedAt': DateTime.now().toIso8601String(),
      'sheets': <String, dynamic>{},
    };
  }

  Future<Map<String, dynamic>> _decodeDiaryArchive(String? raw) async {
    if (raw == null || raw.trim().isEmpty) return _emptyDiaryArchive();

    try {
      final archive = await _decodeOculumJsonMap(raw);
      if (archive['sheets'] is! Map) {
        archive['sheets'] = <String, dynamic>{};
      }
      return archive;
    } catch (_) {
      return _emptyDiaryArchive();
    }
  }

  List<String> _archiveDiaryPages(dynamic value) {
    if (value is Map && value['pages'] is List) {
      return (value['pages'] as List).map((x) => '$x').toList();
    }
    if (value is List) {
      return value.map((x) => '$x').toList();
    }
    return <String>[];
  }

  int _diaryPageQuality(String page) {
    if (_diaryPageLooksPlaceholder(page)) return 0;
    final clean = cleanUiText(page).trim();
    if (clean.isEmpty) return 0;
    final words = clean.split(RegExp(r'\s+')).where((x) => x.isNotEmpty).length;
    return clean.length + words * 6;
  }

  String firmaDiarioSalvataggio(Map<String, dynamic> data) {
    final tokens = <String>[];

    void collectSheetList(dynamic rawSheets, {String? campaignId}) {
      if (rawSheets is! List) return;

      for (int i = 0; i < rawSheets.length; i++) {
        final rawSheet = rawSheets[i];
        if (rawSheet is! Map) continue;
        final sheet = Map<String, dynamic>.from(rawSheet);
        final pages = _diaryPagesFromSheet(sheet)
            .where((page) => !_diaryPageLooksPlaceholder(page))
            .map(_normalizeDiaryPage)
            .where((page) => page.isNotEmpty)
            .toList(growable: false);
        if (pages.isEmpty) continue;

        tokens.addAll(_diarySheetArchiveKeys(sheet, i, campaignId: campaignId));
        tokens.addAll(pages);
      }
    }

    collectSheetList(data['schedePersonaggio']);

    final campaigns = data['campaigns'];
    if (campaigns is List) {
      for (final rawCampaign in campaigns.whereType<Map>()) {
        final campaign = Map<String, dynamic>.from(rawCampaign);
        collectSheetList(
          campaign['schedePersonaggio'],
          campaignId: '${campaign['id'] ?? ''}',
        );
      }
    }

    if (tokens.isEmpty) return '';
    final encoded = jsonEncode(tokens);
    return '${encoded.length}:${encoded.hashCode}';
  }

  bool _diaryListContainsNormalized(List<String> pages, String candidate) {
    return pages.contains(candidate);
  }

  bool _diaryCandidateExtendsCurrent(String current, String candidate) {
    final currentNormalized = _normalizeDiaryPage(current);
    final candidateNormalized = _normalizeDiaryPage(candidate);
    if (currentNormalized.length < 24) return false;
    if (candidateNormalized.length <= currentNormalized.length + 30) {
      return false;
    }
    return candidateNormalized.startsWith(currentNormalized);
  }

  bool _mergeDiaryPagesIntoSlotList(
    List<String> target,
    List<String> incoming, {
    bool replaceMeaningfulWithRicher = false,
    bool recoverLostContinuations = false,
  }) {
    var changed = false;

    for (int i = 0; i < incoming.length; i++) {
      final candidate = incoming[i];

      if (i >= target.length) {
        if (!_diaryListContainsNormalized(target, candidate)) {
          target.add(candidate);
          changed = true;
        }
        continue;
      }

      final current = target[i];
      final currentQuality = _diaryPageQuality(current);
      final candidateQuality = _diaryPageQuality(candidate);
      final sameText = current == candidate;

      if (sameText) continue;

      if (currentQuality == 0 && candidateQuality > 0) {
        if (!_diaryListContainsNormalized(target, candidate)) {
          target.add(candidate);
        }
        changed = true;
      } else if (recoverLostContinuations &&
          _diaryCandidateExtendsCurrent(current, candidate) &&
          !_diaryListContainsNormalized(target, candidate)) {
        target.add(candidate);
        changed = true;
      } else if (replaceMeaningfulWithRicher &&
          candidateQuality > currentQuality + 30 &&
          !_diaryListContainsNormalized(target, candidate)) {
        target.add(candidate);
        changed = true;
      }
    }

    return changed;
  }

  List<String> _preserveDiaryPagesForSheetSave(
    Map<String, dynamic> next,
    Map<String, dynamic> previous,
  ) {
    final pages = _diaryPagesFromSheet(next);
    final previousPages = _diaryPagesFromSheet(previous);
    if (pages.length < previousPages.length) {
      pages.addAll(previousPages.skip(pages.length));
    }
    return pages;
  }

  bool _mergeDiaryPagesIntoArchiveEntry(
    Map<String, dynamic> entry,
    List<String> incoming,
  ) {
    final pages = _archiveDiaryPages(entry['pages']);
    final changed = _mergeDiaryPagesIntoSlotList(
      pages,
      incoming,
      replaceMeaningfulWithRicher: true,
    );
    if (changed || entry['pages'] is! List) {
      entry['pages'] = pages;
      entry['updatedAt'] = DateTime.now().toIso8601String();
    }
    return changed;
  }

  int _mergeDiariesFromSaveDataIntoArchive(
    Map<String, dynamic> archive,
    Map<String, dynamic> data,
  ) {
    final sheetsArchive = Map<String, dynamic>.from(
      archive['sheets'] is Map ? archive['sheets'] as Map : const {},
    );
    var changed = 0;

    void mergeSheetList(dynamic rawSheets, {String? campaignId}) {
      if (rawSheets is! List) return;

      for (int i = 0; i < rawSheets.length; i++) {
        final rawSheet = rawSheets[i];
        if (rawSheet is! Map) continue;
        final sheet = Map<String, dynamic>.from(rawSheet);
        final pages = _diaryPagesFromSheet(sheet);
        if (pages.every(_diaryPageLooksPlaceholder)) continue;

        final keys = _diarySheetArchiveKeys(sheet, i, campaignId: campaignId);

        for (final key in keys) {
          final rawEntry = sheetsArchive[key];
          final entry = rawEntry is Map
              ? Map<String, dynamic>.from(rawEntry)
              : <String, dynamic>{};
          entry['name'] = '${sheet['nome'] ?? ''}';
          entry['type'] = '${sheet['tipoScheda'] ?? ''}';
          entry['sheetTag'] = '${sheet['sheetTag'] ?? sheet['id'] ?? ''}';
          entry['campaignId'] = campaignId ?? '';

          if (_mergeDiaryPagesIntoArchiveEntry(entry, pages)) {
            changed++;
          }
          sheetsArchive[key] = entry;
        }
      }
    }

    mergeSheetList(data['schedePersonaggio']);

    final campaigns = data['campaigns'];
    if (campaigns is List) {
      for (final rawCampaign in campaigns.whereType<Map>()) {
        final campaign = Map<String, dynamic>.from(rawCampaign);
        mergeSheetList(
          campaign['schedePersonaggio'],
          campaignId: '${campaign['id'] ?? ''}',
        );
      }
    }

    archive['sheets'] = sheetsArchive;
    if (changed > 0) {
      archive['updatedAt'] = DateTime.now().toIso8601String();
    }
    return changed;
  }

  Future<Map<String, dynamic>?> _decodeSaveDataForDiaryArchive(
    String? raw,
  ) async {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      return await _decodeOculumJsonMap(raw);
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> _buildDiaryArchiveFromRecentSaves(
    SharedPreferences prefs, {
    Map<String, dynamic>? currentData,
    String? currentRaw,
  }) async {
    final archive = await _decodeDiaryArchive(
      await _readSaveBlob(prefs, _diaryArchiveSaveKey),
    );
    final sourceSignatures = Map<String, dynamic>.from(
      archive['sourceSignatures'] is Map
          ? archive['sourceSignatures'] as Map
          : const <String, dynamic>{},
    );
    final archiveAlreadyPopulated =
        archive['sheets'] is Map && (archive['sheets'] as Map).isNotEmpty;
    final migrateExistingArchive =
        archiveAlreadyPopulated && sourceSignatures.isEmpty;
    final seenRawSignatures = <String>{};
    var archiveChanged = false;

    final sources = <String, String>{
      'backup3': _backupSaveKey3,
      'backup2': _backupSaveKey2,
      'backup1': _backupSaveKey1,
      'verified': _verifiedSaveKey,
      'pending': _pendingSaveKey,
      'current': _OculumHomePageState.saveKey,
    };

    for (final source in sources.entries) {
      String? signature;
      String? raw;

      if (source.key == 'current' &&
          currentRaw != null &&
          currentRaw.isNotEmpty) {
        raw = currentRaw;
        signature = _oculumRawSampleSignature(raw);
      } else {
        signature = await _readSaveBlobSignature(prefs, source.value);
      }

      if (signature == null || signature.isEmpty) continue;
      if (!seenRawSignatures.add(signature)) {
        if ('${sourceSignatures[source.key] ?? ''}' != signature) {
          sourceSignatures[source.key] = signature;
          archiveChanged = true;
        }
        continue;
      }
      if ('${sourceSignatures[source.key] ?? ''}' == signature) continue;

      raw ??= await _readSaveBlob(prefs, source.value);
      if (raw == null || raw.trim().isEmpty) {
        continue;
      }
      if (source.key != 'current') {
        await _writeSaveBlobSignature(prefs, source.value, raw);
      }

      // Existing v1 archives were produced by this same complete scan. During
      // the first metadata upgrade, record their sources without decoding all
      // backup blobs again; currentData is still merged below.
      if (!migrateExistingArchive) {
        final data = await _decodeSaveDataForDiaryArchive(raw);
        if (data != null &&
            _mergeDiariesFromSaveDataIntoArchive(archive, data) > 0) {
          archiveChanged = true;
        }
      }
      sourceSignatures[source.key] = signature;
      archiveChanged = true;
    }

    if (currentData != null) {
      if (_mergeDiariesFromSaveDataIntoArchive(archive, currentData) > 0) {
        archiveChanged = true;
      }
      final currentDiarySignature = firmaDiarioSalvataggio(currentData);
      if ('${archive['currentDiarySignature'] ?? ''}' !=
          currentDiarySignature) {
        archive['currentDiarySignature'] = currentDiarySignature;
        archiveChanged = true;
      }
    }
    archive['sourceSignatures'] = sourceSignatures;
    if (archiveChanged) {
      await _writeSaveBlob(
        prefs,
        _diaryArchiveSaveKey,
        await _encodeOculumJsonMap(archive),
      );
    }
    if (currentData != null) {
      await prefs.setString(
        _diaryArchiveCurrentDiarySignatureKey,
        firmaDiarioSalvataggio(currentData),
      );
    }
    return archive;
  }

  List<String> _candidateDiaryPagesFromArchive(
    Map<String, dynamic> archive,
    Map<String, dynamic> sheet,
    int index, {
    String? campaignId,
  }) {
    final sheetsArchive = archive['sheets'] is Map
        ? archive['sheets'] as Map
        : const {};
    final candidates = <String>[];

    for (final key in _diarySheetArchiveKeys(
      sheet,
      index,
      campaignId: campaignId,
    )) {
      final pages = _archiveDiaryPages(sheetsArchive[key]);
      for (final page in pages) {
        if (!_diaryListContainsNormalized(candidates, page)) {
          candidates.add(page);
        }
      }
    }

    return candidates;
  }

  int _recoverDiaryPagesIntoSaveData(
    Map<String, dynamic> data,
    Map<String, dynamic> archive,
  ) {
    var restored = 0;

    void recoverSheetList(dynamic rawSheets, {String? campaignId}) {
      if (rawSheets is! List) return;

      for (int i = 0; i < rawSheets.length; i++) {
        final rawSheet = rawSheets[i];
        if (rawSheet is! Map) continue;
        final sheet = Map<String, dynamic>.from(rawSheet);
        final currentPages = _diaryPagesFromSheet(sheet);
        final candidatePages = _candidateDiaryPagesFromArchive(
          archive,
          sheet,
          i,
          campaignId: campaignId,
        );

        if (candidatePages.isEmpty) continue;

        final before = currentPages.length;
        final changed = _mergeDiaryPagesIntoSlotList(
          currentPages,
          candidatePages,
          recoverLostContinuations: true,
        );
        if (!changed) continue;

        sheet['diarioPagine'] = currentPages;
        rawSheets[i] = sheet;
        final added = max(0, currentPages.length - before);
        restored += added > 0 ? added : 1;
      }
    }

    recoverSheetList(data['schedePersonaggio']);

    final campaigns = data['campaigns'];
    if (campaigns is List) {
      for (int i = 0; i < campaigns.length; i++) {
        final rawCampaign = campaigns[i];
        if (rawCampaign is! Map) continue;
        final campaign = Map<String, dynamic>.from(rawCampaign);
        recoverSheetList(
          campaign['schedePersonaggio'],
          campaignId: '${campaign['id'] ?? ''}',
        );
        campaigns[i] = campaign;
      }
    }

    return restored;
  }

  Future<int> _recoverDiariesFromRecentSaves(
    SharedPreferences prefs,
    Map<String, dynamic> data,
    String currentRaw, {
    bool applyToLoadedState = false,
  }) async {
    final archive = await _buildDiaryArchiveFromRecentSaves(
      prefs,
      currentData: data,
      currentRaw: currentRaw,
    );
    var restored = _recoverDiaryPagesIntoSaveData(data, archive);

    if (applyToLoadedState && restored > 0 && mounted) {
      setState(() {
        final liveData = <String, dynamic>{
          'schedePersonaggio': schedePersonaggio,
          'campaigns': campagneOculum,
        };
        final restoredLive = _recoverDiaryPagesIntoSaveData(liveData, archive);
        restored = max(restored, restoredLive);

        if (schedaCorrente >= 0 && schedaCorrente < schedePersonaggio.length) {
          final recoveredCurrentPages = _diaryPagesFromSheet(
            schedePersonaggio[schedaCorrente],
          );
          _mergeDiaryPagesIntoSlotList(
            diarioPagine,
            recoveredCurrentPages,
            recoverLostContinuations: true,
          );
        }
      });
    }

    if (restored > 0) {
      _mergeDiariesFromSaveDataIntoArchive(archive, data);
      final currentDiarySignature = firmaDiarioSalvataggio(data);
      archive['currentDiarySignature'] = currentDiarySignature;
      await _writeSaveBlob(
        prefs,
        _diaryArchiveSaveKey,
        await _encodeOculumJsonMap(archive),
      );
      await prefs.setString(
        _diaryArchiveCurrentDiarySignatureKey,
        currentDiarySignature,
      );
    }

    return restored;
  }

  void _schedulePostLoadMaintenance({
    required Future<SharedPreferences> prefsFuture,
    required Map<String, dynamic> data,
    required String raw,
    required int loadedRevision,
    required Stopwatch loadWatch,
  }) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      postLoadMaintenance = () async {
        // Lascia completare il primo frame e le prime interazioni prima di
        // iniziare scansioni di backup, archivio diari e firme complete.
        await Future<void>.delayed(const Duration(milliseconds: 350));
        if (!mounted) return;

        try {
          final prefs = await prefsFuture;
          await _migrateMatchingLargePreferenceMirrors(prefs);
          var restored = 0;
          if (!await _diaryArchiveCoversCurrentData(prefs, data)) {
            restored = await _recoverDiariesFromRecentSaves(
              prefs,
              data,
              raw,
              applyToLoadedState: true,
            );
          }

          if (!mounted) return;
          if (restored > 0) {
            setState(() {
              risultato = t(
                'Recupero diario completato: ripristinate $restored pagine dai salvataggi recenti.',
                'Diary recovery completed: restored $restored pages from recent saves.',
              );
              aggiungiLog(risultato);
            });
            await salvaDatiSoloLocale();
          }

          final loadedContentSignature =
              await firmaContenutoSalvataggioNonBloccante(data);
          if (mounted &&
              salvataggioRevisione == loadedRevision &&
              !salvataggioMutazioneNota) {
            ultimoSalvataggioContenutoFirma = loadedContentSignature;
          }

          await _creaBackupDelSalvataggioCorrente(prefs);
          if (kDebugMode || kProfileMode) {
            debugPrint(
              'Oculum load maintenance: ${raw.length} chars completed in '
              '${loadWatch.elapsedMilliseconds} ms.',
            );
          }
        } catch (error, stackTrace) {
          // La scheda e gia caricata e utilizzabile. Un errore nella
          // manutenzione differita non deve mai sostituire o cancellare lo
          // stato visibile; verra ritentata al caricamento successivo.
          debugPrint('Oculum post-load maintenance skipped: $error');
          if (kDebugMode) debugPrint('$stackTrace');
        }
      }();
    });
  }

  Future<void> _archiveDiaryForSheetBeforeRemoval(int index) async {
    if (index < 0 || index >= schedePersonaggio.length) return;

    final sheet = oculumCopyJsonTree(schedaJsonAt(index)) as Map;
    final safeSheet = Map<String, dynamic>.from(sheet);
    final pages = _diaryPagesFromSheet(safeSheet);
    if (pages.isEmpty || pages.every(_diaryPageLooksPlaceholder)) return;

    final prefs = await _prefs();
    await _buildDiaryArchiveFromRecentSaves(
      prefs,
      currentData: <String, dynamic>{
        'activeCampaignId': activeCampaignId,
        'schedePersonaggio': <Map<String, dynamic>>[safeSheet],
        'campaigns': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': activeCampaignId,
            'schedePersonaggio': <Map<String, dynamic>>[safeSheet],
          },
        ],
      },
    );
  }

  Future<void> _creaBackupDelSalvataggioCorrente(
    SharedPreferences prefs, {
    bool force = false,
    Future<String?>? currentRead,
    bool preserveAnyData = false,
  }) async {
    final now = DateTime.now();
    final lastRotation = ultimaRotazioneBackupAt;
    if (!force &&
        lastRotation != null &&
        now.difference(lastRotation) < const Duration(seconds: 45)) {
      return;
    }

    final current =
        await (currentRead ??
            _readSaveBlob(prefs, _OculumHomePageState.saveKey));
    if (current == null || current.isEmpty) return;
    if (!preserveAnyData && !await _rawLooksLikeMeaningfulSave(current)) return;

    final backup1 = await _readSaveBlob(prefs, _backupSaveKey1);
    if (backup1 == current) return;

    final backup2 = await _readSaveBlob(prefs, _backupSaveKey2);
    if (backup2 != null && backup2.isNotEmpty) {
      await _writeSaveBlob(prefs, _backupSaveKey3, backup2);
    }
    if (backup1 != null && backup1.isNotEmpty) {
      await _writeSaveBlob(prefs, _backupSaveKey2, backup1);
    }
    await _writeSaveBlob(prefs, _backupSaveKey1, current);
    ultimaRotazioneBackupAt = now;
  }

  // Only an explicit deletion may leave the last, already empty campaign
  // as the whole store. Never infer that intent from a default sheet or log.
  String? _onlyCampaignId(Map<String, dynamic> data) {
    final id = data['activeCampaignId'];
    final rows = data['campaigns'];
    if (id is! String || id.isEmpty || rows is! List || rows.length != 1) {
      return null;
    }
    final row = rows.single;
    if (row is! Map || row['id'] != id) return null;
    final sheets = row['schedePersonaggio'];
    final root = data['schedePersonaggio'];
    return sheets is List &&
            sheets.isNotEmpty &&
            root is List &&
            root.length == sheets.length &&
            root.every((sheet) => sheet is Map) &&
            sheets.every((sheet) => sheet is Map)
        ? id
        : null;
  }

  bool _isConfirmedEmptyStore(Map<String, dynamic> data) =>
      data[_emptyAfterDeletionKey] is String &&
      data[_emptyAfterDeletionKey] == _onlyCampaignId(data);

  Future<bool> _canKeepEmptyCampaign(
    String? raw,
    String id,
    int sheetCount,
    Set<String> removed,
  ) async {
    if (raw == null || raw.isEmpty || removed.contains(id)) return false;
    try {
      final previous = await _decodeOculumJsonMap(raw);
      if (_isConfirmedEmptyStore(previous) &&
          previous[_emptyAfterDeletionKey] == id) {
        return (previous['schedePersonaggio'] as List).length == sheetCount &&
            !_saveDataLooksMeaningful(previous);
      }
      final rows = previous['campaigns'];
      if (removed.isEmpty || rows is! List || rows.length < 2) return false;
      final survivors = rows.where(
        (row) => row is! Map || !removed.contains(row['id']),
      );
      if (survivors.length != 1) return false;
      final kept = survivors.single;
      if (kept is! Map ||
          kept['id'] != id ||
          kept['schedePersonaggio'] is! List ||
          (kept['schedePersonaggio'] as List).length != sheetCount) {
        return false;
      }
      // The root mirrors the old active campaign. Disregard its sheets only
      // when the user explicitly removed that campaign.
      previous['campaigns'] = [kept];
      if (removed.contains(previous['activeCampaignId'])) {
        previous.remove('schedePersonaggio');
      }
      return !_saveDataLooksMeaningful(previous);
    } catch (_) {
      return false;
    }
  }

  Future<String?> _firstMeaningfulBackupRaw(
    SharedPreferences prefs, {
    String? exclude,
  }) async {
    for (final key in <String>[
      _pendingSaveKey,
      _verifiedSaveKey,
      if (!kIsWeb) _OculumHomePageState.saveKey,
      _backupSaveKey1,
      _backupSaveKey2,
      _backupSaveKey3,
    ]) {
      final raw = key == _OculumHomePageState.saveKey
          ? await _readSaveBlobFileOnly(key, interruptedBackup: true)
          : await _readSaveBlob(prefs, key);
      if (raw == null || raw.isEmpty || raw == exclude) continue;
      try {
        final candidate = await _decodeOculumJsonMap(raw);
        if (_saveDataLooksMeaningful(candidate) ||
            _isConfirmedEmptyStore(candidate)) {
          return raw;
        }
      } catch (_) {
        // A damaged candidate is kept on disk while recovery looks for a valid copy.
      }
    }
    return null;
  }

  Future<({bool saved, String encoded, String contentSignature})>
  _scriviSalvataggioProtetto(
    SharedPreferences prefs,
    Map<String, dynamic> data, {
    bool Function()? stillAuthorized,
    Set<String> removedCampaigns = const {},
  }) async {
    if (salvataggioBloccatoPerErrore) {
      debugPrint(
        'Scrittura salvataggio bloccata per proteggere i dati vecchi.',
      );
      return (saved: false, encoded: '', contentSignature: '');
    }

    // Never use a marker supplied by an import to authorize a write.
    data.remove(_emptyAfterDeletionKey);
    var dataLooksMeaningful = _saveDataLooksMeaningful(data);
    Future<String?>? previousRead;
    if (!dataLooksMeaningful) {
      final id = _onlyCampaignId(data);
      if (id != null) {
        previousRead = _readSaveBlob(prefs, _OculumHomePageState.saveKey);
        final allowed = await _canKeepEmptyCampaign(
          await previousRead,
          id,
          (data['schedePersonaggio'] as List).length,
          removedCampaigns,
        );
        dataLooksMeaningful = _saveDataLooksMeaningful(data);
        if (!dataLooksMeaningful && allowed && id == _onlyCampaignId(data)) {
          data[_emptyAfterDeletionKey] = id;
          dataLooksMeaningful = true;
        }
      }
    }
    final diarySignature = firmaDiarioSalvataggio(data);
    final dataRevision = readIntValue(
      data['saveRevision'],
      fallback: salvataggioRevisione,
    );
    final payload = await codificaSalvataggioPerStorage(data);
    final encoded = payload.encoded;
    final contentSignature = payload.contentSignature;
    if (contentSignature == ultimoSalvataggioContenutoFirma) {
      return (
        saved: false,
        encoded: encoded,
        contentSignature: contentSignature,
      );
    }
    previousRead ??= _readSaveBlob(prefs, _OculumHomePageState.saveKey);
    final previous = await previousRead;

    // Se esiste un salvataggio vero e la nuova scrittura sembra una scheda vuota,
    // non lo sovrascrivo. Il reset intenzionale usa cancellaSalvataggio().
    if (!dataLooksMeaningful && await _rawLooksLikeMeaningfulSave(previous)) {
      salvataggioBloccatoPerErrore = true;
      ultimoErroreCaricamentoSalvataggio =
          'Scrittura bloccata: la nuova memoria sembrava vuota e avrebbe sovrascritto un salvataggio esistente.';
      risultato = ultimoErroreCaricamentoSalvataggio;
      aggiungiLog(risultato);
      return (
        saved: false,
        encoded: encoded,
        contentSignature: contentSignature,
      );
    }

    await _creaBackupDelSalvataggioCorrente(prefs, currentRead: previousRead);
    Future<void> updateDiaryArchive() async {
      if (diarySignature.isEmpty ||
          diarySignature == ultimoArchivioDiarioFirma) {
        return;
      }
      await _buildDiaryArchiveFromRecentSaves(
        prefs,
        currentData: data,
        currentRaw: previous,
      );
      ultimoArchivioDiarioFirma = diarySignature;
    }

    if (stillAuthorized == null) {
      await updateDiaryArchive();
    }
    if (stillAuthorized?.call() == false) {
      return (
        saved: false,
        encoded: encoded,
        contentSignature: contentSignature,
      );
    }
    await _writeSaveBlob(prefs, _pendingSaveKey, encoded);
    final writeOk = await _writeSaveBlob(
      prefs,
      _OculumHomePageState.saveKey,
      encoded,
    );
    String? verified;
    if (writeOk) {
      verified = await _readSaveBlob(prefs, _OculumHomePageState.saveKey);
      if (!kIsWeb && verified != encoded) {
        // Avoid blocking reload on every save; force a reload only on mismatch.
        await prefs.reload();
        verified = await _readSaveBlob(prefs, _OculumHomePageState.saveKey);
      }
    }
    if (!writeOk || verified != encoded) {
      salvataggioFallimentiConsecutivi++;
      ultimoErroreCaricamentoSalvataggio =
          'Scrittura salvataggio non verificata: i dati non sono stati confermati dal disco.';
      risultato = ultimoErroreCaricamentoSalvataggio;
      aggiungiLog(risultato);
      return (
        saved: false,
        encoded: encoded,
        contentSignature: contentSignature,
      );
    }

    await _writeSaveBlob(prefs, _verifiedSaveKey, encoded);
    await _removeSaveBlob(prefs, _pendingSaveKey);
    salvataggioFallimentiConsecutivi = 0;
    salvataggioRevisione = dataRevision;
    ultimoSalvataggioCompletatoAt = DateTime.now();
    ultimoSalvataggioFirma = '${encoded.length}:$dataRevision';
    ultimoSalvataggioContenutoFirma = contentSignature;
    ultimoRawSalvataggioConfermato = verified;
    if (stillAuthorized?.call() == true) {
      await updateDiaryArchive();
    }
    return (saved: true, encoded: encoded, contentSignature: contentSignature);
  }

  Future<void> salvaSchedaCorrenteInMemoriaNonBloccante() async {
    if (schedePersonaggio.isEmpty) {
      final next = statoCorrenteJson();
      next['localUpdatedAt'] = DateTime.now().toIso8601String();
      schedePersonaggio.add(next);
      schedaCorrente = 0;
      assicuraTagSchede();
      salvataggioMutazioneNota = false;
      return;
    }

    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      schedaCorrente = 0;
    }

    ensureActiveSlimeForm();
    while (true) {
      final inputRevision = salvataggioMutazioneRevisione;
      final mutationKnown = salvataggioMutazioneNota;
      final snapshotWatch = Stopwatch()..start();
      final previous = Map<String, dynamic>.from(
        schedePersonaggio[schedaCorrente],
      );
      final next = <String, dynamic>{...previous, ...statoCorrenteJson()};
      next['diarioPagine'] = _preserveDiaryPagesForSheetSave(next, previous);

      bool hasMeaningfulValue(dynamic value) {
        if (value == null) return false;
        if (value is String) return value.trim().isNotEmpty;
        if (value is Iterable) return value.isNotEmpty;
        if (value is Map) return value.isNotEmpty;
        return true;
      }

      void preservePreviousIfCurrentLost(String key) {
        if (!hasMeaningfulValue(previous[key])) return;
        if (hasMeaningfulValue(next[key])) return;
        next[key] = previous[key];
      }

      for (final key in <String>[
        // Le note libere possono essere ancora in composizione quando una
        // fotografia precedente termina di elaborarsi. Non sostituiamo testo
        // già salvato con un valore vuoto durante quell'intervallo.
        'background',
        'notePersonaggio',
        'textAttachments',
        'titoli',
        'trattiRazziali',
        'inventario',
        'skills',
        'arti',
        'diarioPagine',
        'journalEntries',
        'draftNotes',
        'hiddenEyeStats',
        'reputations',
        'reputationFolders',
        'chainedFateCompletedIds',
        'fateArtSlotMilestones',
        'levelMilestoneClaims',
        'levelMilestoneReserve',
        'logEventi',
        'partyMembri',
        'customDamageTypes',
        'elementColorOverrides',
        'immaginePersonaggioBase64',
      ]) {
        preservePreviousIfCurrentLost(key);
      }

      final previousName = '${previous['nome'] ?? ''}'.trim();
      final nextName = '${next['nome'] ?? ''}'.trim();
      if (previousName.isNotEmpty &&
          previousName != '???' &&
          (nextName.isEmpty || nextName == '???')) {
        next['nome'] = previousName;
      }

      const realtimeKeys = <String>[
        'realtimeSharedSheet',
        'realtimeSourceKey',
        'realtimeSourceSheetTag',
        'realtimeOwnerTag',
        'realtimeOwnerName',
        'realtimeCampaignId',
        'realtimeCampaignName',
        'realtimeSharedAt',
        'realtimeReceivedAt',
        'realtimeLocalSheetTag',
        'realtimeDirtyLocal',
        'realtimeDirtyAt',
        'realtimeOwnerEditSequence',
        'realtimeOwnerEditRoom',
        'realtimeOwnerEditFieldSequences',
        'claimedEncounterRewardIds',
        'firstKillPending',
        'firstKillRolls',
        'firstDefeatExperienceHistory',
        'runicOpenUsedEncounter',
        'experienceFamilyId',
        'subtraitRollUseCounts',
        'dustLastFightEnemyStats',
        'localUpdatedAt',
        'realtimeRestrictedByMaster',
        'realtimeReadOnlyByMaster',
        'publicTokenSide',
        'publicInitiativeBase',
        'publicInitiativeTotal',
        'publicInitiativeRollHidden',
        'realtimeCoMaster',
        'realtimeShareWithFriends',
      ];
      snapshotWatch.stop();

      final workerWatch = Stopwatch()..start();
      final beforeComparable = Map<String, dynamic>.from(previous);
      final afterComparable = Map<String, dynamic>.from(next);
      for (final key in realtimeKeys) {
        beforeComparable.remove(key);
        afterComparable.remove(key);
      }
      final contentChanged =
          mutationKnown ||
          !oculumJsonContentEquals(beforeComparable, afterComparable);
      final previousSnapshot = contentChanged && !applyingHistorySnapshot
          ? oculumCopyJsonTree(previous)
          : null;
      workerWatch.stop();

      // Se l'utente ha cambiato ancora qualcosa mentre l'isolate lavorava,
      // scarta la fotografia vecchia e prepara direttamente l'ultima.
      if (inputRevision != salvataggioMutazioneRevisione) {
        continue;
      }

      if (contentChanged && !applyingHistorySnapshot) {
        undoHistory.add(<String, dynamic>{
          'index': schedaCorrente,
          'sheet': previousSnapshot,
        });
        if (undoHistory.length > 80) {
          undoHistory.removeAt(0);
        }
        redoHistory.clear();
      }

      for (final key in realtimeKeys) {
        if (previous.containsKey(key)) {
          next[key] = previous[key];
        }
      }

      final previousLocalUpdatedAt = '${previous['localUpdatedAt'] ?? ''}'
          .trim();
      if (contentChanged || previousLocalUpdatedAt.isEmpty) {
        next['localUpdatedAt'] = DateTime.now().toIso8601String();
      } else {
        next['localUpdatedAt'] = previousLocalUpdatedAt;
      }

      if (readBoolValue(previous['realtimeSharedSheet']) &&
          !readBoolValue(previous['realtimeReadOnlyByMaster']) &&
          !applyingRealtimeRemoteSheet &&
          contentChanged) {
        next['realtimeDirtyLocal'] = true;
        next['realtimeDirtyAt'] = DateTime.now().toIso8601String();
      }

      schedePersonaggio[schedaCorrente] = next;
      _notifyReviewSheetReplaced();
      if (contentChanged) syncFallenEyeFromSheet(next, previous: previous);
      salvataggioMutazioneNota = false;
      if (kDebugMode || kProfileMode) {
        debugPrint(
          'Oculum save profile: snapshot UI ${snapshotWatch.elapsedMicroseconds} us, '
          'history worker ${workerWatch.elapsedMicroseconds} us, '
          'UI JSON serializations 0.',
        );
      }
      return;
    }
  }

  void salvaSchedaCorrenteInMemoria({
    bool verifyHistory = false,
    bool inventoryTakenByBandits = false,
  }) {
    syncPawnCreatureFromCurrentSheet();
    if (schedePersonaggio.isEmpty) {
      final next = statoCorrenteJson();
      next['localUpdatedAt'] = DateTime.now().toIso8601String();
      schedePersonaggio.add(next);
      schedaCorrente = 0;
      assicuraTagSchede();
      return;
    }

    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      schedaCorrente = 0;
    }

    ensureActiveSlimeForm();
    final previous = Map<String, dynamic>.from(
      schedePersonaggio[schedaCorrente],
    );
    final next = <String, dynamic>{...previous, ...statoCorrenteJson()};
    registraPerditaVitaMantenimentoOcchiCaduti(
      ownerSheetId: '${previous['sheetTag'] ?? previous['id'] ?? ''}',
      previousHp: readIntValue(previous['currentHp']),
      currentHp: readIntValue(next['currentHp']),
    );
    next['diarioPagine'] = _preserveDiaryPagesForSheetSave(next, previous);

    bool hasMeaningfulValue(dynamic value) {
      if (value == null) return false;
      if (value is String) return value.trim().isNotEmpty;
      if (value is Iterable) return value.isNotEmpty;
      if (value is Map) return value.isNotEmpty;
      return true;
    }

    void preservePreviousIfCurrentLost(String key) {
      if (!hasMeaningfulValue(previous[key])) return;
      if (hasMeaningfulValue(next[key])) return;
      next[key] = previous[key];
    }

    for (final key in <String>[
      'textAttachments',
      'titoli',
      'trattiRazziali',
      if (!inventoryTakenByBandits) 'inventario',
      'skills',
      'arti',
      'diarioPagine',
      'journalEntries',
      'draftNotes',
      'hiddenEyeStats',
      'reputations',
      'reputationFolders',
      'chainedFateCompletedIds',
      'fateArtSlotMilestones',
      'levelMilestoneClaims',
      'levelMilestoneReserve',
      'logEventi',
      'partyMembri',
      'customDamageTypes',
      'elementColorOverrides',
      'immaginePersonaggioBase64',
    ]) {
      preservePreviousIfCurrentLost(key);
    }

    final previousName = '${previous['nome'] ?? ''}'.trim();
    final nextName = '${next['nome'] ?? ''}'.trim();
    if (previousName.isNotEmpty &&
        previousName != '???' &&
        (nextName.isEmpty || nextName == '???')) {
      next['nome'] = previousName;
    }

    const realtimeKeys = <String>[
      'realtimeSharedSheet',
      'realtimeSourceKey',
      'realtimeSourceSheetTag',
      'realtimeOwnerTag',
      'realtimeOwnerName',
      'realtimeCampaignId',
      'realtimeCampaignName',
      'realtimeSharedAt',
      'realtimeReceivedAt',
      'realtimeLocalSheetTag',
      'realtimeDirtyLocal',
      'realtimeDirtyAt',
      'realtimeOwnerEditSequence',
      'realtimeOwnerEditRoom',
      'realtimeOwnerEditFieldSequences',
      'claimedEncounterRewardIds',
      'firstKillPending',
      'firstKillRolls',
      'firstDefeatExperienceHistory',
      'runicOpenUsedEncounter',
      'experienceFamilyId',
      'subtraitRollUseCounts',
      'dustLastFightEnemyStats',
      'localUpdatedAt',
      'realtimeRestrictedByMaster',
      'realtimeReadOnlyByMaster',
      'publicTokenSide',
      'publicInitiativeBase',
      'publicInitiativeTotal',
      'publicInitiativeRollHidden',
      'realtimeCoMaster',
      'realtimeShareWithFriends',
    ];

    Map<String, dynamic> comparableSheet(Map<String, dynamic> sheet) {
      final copy = Map<String, dynamic>.from(sheet);
      for (final key in realtimeKeys) {
        copy.remove(key);
      }
      return copy;
    }

    // During undo/redo a pending notification alone must not replace the
    // real edit with an identical snapshot or clear the redo stack.
    final contentChanged =
        (!verifyHistory && salvataggioMutazioneNota) ||
        !oculumJsonContentEquals(
          comparableSheet(previous),
          comparableSheet(next),
        );

    if (contentChanged && !applyingHistorySnapshot) {
      undoHistory.add(<String, dynamic>{
        'index': schedaCorrente,
        'sheet': oculumCopyJsonTree(previous),
      });
      if (undoHistory.length > 80) {
        undoHistory.removeAt(0);
      }
      redoHistory.clear();
    }

    for (final key in realtimeKeys) {
      if (previous.containsKey(key)) {
        next[key] = previous[key];
      }
    }

    final previousLocalUpdatedAt = '${previous['localUpdatedAt'] ?? ''}'.trim();
    if (contentChanged || previousLocalUpdatedAt.isEmpty) {
      next['localUpdatedAt'] = DateTime.now().toIso8601String();
    } else {
      next['localUpdatedAt'] = previousLocalUpdatedAt;
    }

    if (readBoolValue(previous['realtimeSharedSheet']) &&
        !readBoolValue(previous['realtimeReadOnlyByMaster']) &&
        !applyingRealtimeRemoteSheet &&
        contentChanged) {
      next['realtimeDirtyLocal'] = true;
      next['realtimeDirtyAt'] = DateTime.now().toIso8601String();
    }

    schedePersonaggio[schedaCorrente] = next;
    _notifyReviewSheetReplaced();
    if (contentChanged) syncFallenEyeFromSheet(next, previous: previous);
    salvataggioMutazioneNota = false;
  }

  Map<String, dynamic> currentHistorySnapshot() {
    return <String, dynamic>{
      'index': schedaCorrente,
      'sheet': oculumCopyJsonTree(statoCorrenteJson()),
    };
  }

  void restoreHistorySnapshot(Map<String, dynamic> snapshot) {
    final index = readIntValue(snapshot['index'], fallback: schedaCorrente);
    dynamic rawSheet = snapshot['sheet'];
    if (rawSheet is! Map) {
      final encoded = '${snapshot['sheetJson'] ?? ''}';
      if (encoded.isNotEmpty) {
        try {
          rawSheet = jsonDecode(encoded);
        } catch (_) {
          rawSheet = null;
        }
      }
    }
    if (rawSheet is! Map) return;
    if (index < 0 || index >= schedePersonaggio.length) return;

    final sheet = oculumCopyJsonTree(rawSheet) as Map<String, dynamic>;
    // Undo restores the level and spending, never the right to roll it again.
    final tag = '${sheet['sheetTag'] ?? sheet['id'] ?? ''}';
    if (tag.isNotEmpty && tag == sheetTagAt(index)) {
      final current = _readGatherHistory(
        schedePersonaggio[index]['presaMaterialiLivelli'],
      );
      final saved = _readGatherHistory(sheet['presaMaterialiLivelli']);
      if (current.length > saved.length) sheet['presaMaterialiLivelli'] = current;
    }
    applyingHistorySnapshot = true;
    try {
      schedePersonaggio[index] = sheet;
      schedaCorrente = index;
      caricaStatoDaJson(sheet);
      refreshFallenEyesForOwner(sheet);
    } finally {
      applyingHistorySnapshot = false;
    }
  }

  void annullaUltimaModifica() {
    salvaSchedaCorrenteInMemoria(verifyHistory: true);

    if (undoHistory.isEmpty) {
      setState(() {
        risultato = t('Nessuna modifica da annullare.', 'No change to undo.');
      });
      return;
    }

    final redo = currentHistorySnapshot();
    final snapshot = undoHistory.removeLast();
    setState(() {
      redoHistory.add(redo);
      restoreHistorySnapshot(snapshot);
      risultato = t('Ultima modifica annullata.', 'Last change undone.');
      aggiungiLog(risultato);
    });
    programmaSalvataggio();
  }

  void ripristinaModificaAnnullata() {
    salvaSchedaCorrenteInMemoria(verifyHistory: true);

    if (redoHistory.isEmpty) {
      setState(() {
        risultato = t(
          'Nessuna modifica da ripristinare.',
          'No change to redo.',
        );
      });
      return;
    }

    final undo = currentHistorySnapshot();
    final snapshot = redoHistory.removeLast();
    setState(() {
      undoHistory.add(undo);
      restoreHistorySnapshot(snapshot);
      risultato = t('Modifica ripristinata.', 'Change redone.');
      aggiungiLog(risultato);
    });
    programmaSalvataggio();
  }

  Map<String, dynamic> datiSalvataggioJson({required int revision}) {
    return {
      ...extraTopLevelSaveFields,
      'saveVersion': 11,
      'masterBlindSpots': masterBlindSpots,
      'saveRevision': revision,
      'savedAt': DateTime.now().toIso8601String(),
      'multiScheda': true,
      'schedaCorrente': _monsterSelectedSheet,
      'schedePersonaggio': schedePersonaggio,
      'occhiCaduti': occhiCaduti,
      'activeCampaignId': activeCampaignId,
      'pawnGuardians': pawnGuardians.map((pawn) => pawn.toJson()).toList(),
      'pawnDamageReceipts': pawnDamageReceipts,
      'pawnPendingDamage': pawnPendingDamage,
      'campaigns': campagneOculum,
      'monsterBookPartyDiscoveries': oculumCopyJsonTree(
        monsterBookPartyDiscoveries,
      ),
      'partyChestCampaigns': oculumCopyJsonTree(partyChestCampaigns),
      'oculumFriends': amiciOculum,
      'oculumFriendRequests': pendingOculumFriendRequests,
      'oculumSentFriendRequests': sentOculumFriendRequests,
      'blockedOculumFriends': blockedOculumFriends,
      'oculumUsername': oculumUsernameController.text,
      'realtimeName': realtimeNameController.text,
      'personalMarketLocalOrbArgb': personalMarketLocalOrbArgb,
      'personalMarketScopes': Map.of(personalMarketScopes),
      'personalMarketPending': Map.of(personalMarketPending),
      if (privateMasterMarkets.isNotEmpty)
        'privateMasterMarkets': Map.of(privateMasterMarkets),
      'masterKickRequiresConfirmation': masterKickRequiresConfirmation,
      'masterEnemyFullSheetVisibility': masterEnemyFullSheetVisibility,
      'masterPublicDiceVisible': masterPublicDiceVisible,
      'masterAskPublicDiceConfirmation': masterAskPublicDiceConfirmation,
    };
  }

  Future<void> forzaSalvataggioImmediato({bool soloLocale = false}) async {
    autosaveTimer?.cancel();
    if (soloLocale) {
      await salvaDatiSoloLocale();
    } else {
      await salvaDati();
    }
  }

  Future<void> _salvaDatiSerializzato({required bool soloLocale}) async {
    if (!datiCaricati) return;
    await saveRequestQueue.enqueue(
      soloLocal: soloLocale,
      write: (requestSoloLocal) => _salvaDatiCore(soloLocale: requestSoloLocal),
      onRunningChanged: (running) => salvataggioInCorso = running,
    );
  }

  Future<void> _salvaDatiCore({required bool soloLocale}) async {
    if (!datiCaricati) return;
    oculumProgressProfileCount('fullSaves');

    if (!salvataggioInChiusura) {
      await salvaSchedaCorrenteInMemoriaNonBloccante();
      saveActiveCampaignInMemory();
    }

    final progressRevisionAtSnapshot = progressJournalRevision;
    final prefs = await _prefs();
    final revision = salvataggioRevisione + 1;
    final savePayload = datiSalvataggioJson(revision: revision);
    final lookup = _localCampaigns;
    final removed = Set<String>.of(lookup.removing);
    // Capture only the identifiers belonging to this exact verified write.
    // The active campaign can change while the file is being replaced.
    final confirmed = [
      for (final row in campagneOculum)
        {
          'id': row['id'],
          _campaignDirectoryOwnerKey: row[_campaignDirectoryOwnerKey],
        },
    ];
    final saveResult = await _scriviSalvataggioProtetto(
      prefs,
      savePayload,
      removedCampaigns: removed,
    );
    if (saveResult.saved) {
      await _clearProgressJournalIfCurrent(progressRevisionAtSnapshot);
      await _rememberConfirmedCampaigns(prefs, lookup, confirmed, removed);
    }
    if (!saveResult.saved) return;
    // A staff edit must refresh the same public revision as an owner update.
    // Unchanged saves (notes, HP, knowledge) do not publish another snapshot.
    syncSavedAuraPowerToMasterEncounters();
    if (soloLocale) return;

    // Commit locally before any peer/network operation can stall or fail.
    unawaited(
      sendRealtimeEditedSharedSheetBack().then((sent) {
        if (sent && mounted) unawaited(salvaDatiSoloLocale());
      }),
    );

    final authState = OculumAuthService.instance.state;
    if (!oculumUsesIsolatedSaveProfile &&
        authState.canSyncToCloud &&
        authState.userId != null) {
      final cloudPayload = oculumCloudSaveForAccount(
        savePayload,
        authState.userId!,
      );
      unawaited(
        OculumCloudSaveService.instance.queueLocalSaveForSync(
          authState.userId!,
          payload: cloudPayload,
          encodedPayload: identical(cloudPayload, savePayload)
              ? saveResult.encoded
              : null,
        ),
      );
    }

    // Sincronizza la scheda in rete P2P
    p2pSyncOnSave();
    sendRealtimeCurrentPartySheet();
    sendRealtimeCurrentSheetToFriendsIfEnabled();
  }

  Future<void> salvaDati() {
    notifyReferenceDetailChanged();
    return _salvaDatiSerializzato(soloLocale: false);
  }

  Future<void> salvaDatiSoloLocale() =>
      _salvaDatiSerializzato(soloLocale: true);

  Future<bool> salvaDatiMercatoConfermati(
    String collection,
    String key, {
    String? receiptId,
  }) async {
    await salvaDatiSoloLocale();
    final raw = ultimoRawSalvataggioConfermato;
    if (raw == null || raw.isEmpty) return false;
    final local = await _decodeOculumJsonMap(raw);
    final entries = local[collection];
    if (entries is! Map || entries[key] is! Map) return false;
    if (receiptId == null) return true;
    final state = entries[key] as Map;
    final receipts = state['receipts'];
    return receipts is Map && receipts.containsKey(receiptId);
  }

  Future<bool> importaBackupCompletoProtetto(
    Map<String, dynamic> backup, {
    bool Function()? stillAuthorized,
  }) async {
    bool canRestore() => mounted && (stillAuthorized?.call() ?? true);
    if (!canRestore() || !_saveDataLooksMeaningful(backup)) return false;
    await forzaSalvataggioImmediato(soloLocale: true);
    if (!canRestore()) return false;
    final prefs = await _prefs();
    if (!canRestore()) return false;
    final currentRead = _readSaveBlob(prefs, _OculumHomePageState.saveKey);
    await _creaBackupDelSalvataggioCorrente(
      prefs,
      force: true,
      currentRead: currentRead,
      preserveAnyData: stillAuthorized != null,
    );
    if (stillAuthorized != null) {
      final current = await currentRead;
      if (current != null &&
          current.isNotEmpty &&
          await _readSaveBlob(prefs, _backupSaveKey1) != current) {
        return false;
      }
    }
    if (!canRestore()) return false;
    final imported = _oculumVttDeepMap(backup)
      ..remove('oculumBackup')
      ..remove('versioneBackup')
      ..remove('backupCreatedAt');
    imported[_progressGenerationKey] = generateCampaignId();
    imported['saveVersion'] = max(11, readIntValue(imported['saveVersion']));
    imported['saveRevision'] = salvataggioRevisione + 1;
    imported['savedAt'] = DateTime.now().toIso8601String();
    salvataggioBloccatoPerErrore = false;
    ultimoSalvataggioContenutoFirma = '';
    final written = await _scriviSalvataggioProtetto(
      prefs,
      imported,
      stillAuthorized: stillAuthorized != null ? canRestore : null,
    );
    if (!written.saved) return false;
    // Finish old-generation writes before reading the imported checkpoint.
    if (progressJournalSaveTimer != null) _queueProgressJournalWrite();
    await progressJournalWriteChain.catchError((Object _, StackTrace _) {});
    await caricaDati(allowBackupRecovery: true);
    return true;
  }

  Future<Map<String, dynamic>?> leggiBackupLocalePerCloud(
    String accountId,
    bool Function() stillAuthorized,
  ) async {
    if (!mounted || !datiCaricati || !stillAuthorized()) return null;
    salvaSchedaCorrenteInMemoria();
    saveActiveCampaignInMemory();
    final local = datiSalvataggioJson(revision: salvataggioRevisione);
    if (!_saveDataLooksMeaningful(local)) return null;
    return oculumCloudSaveForAccount(local, accountId);
  }

  Future<bool> ripristinaBackupCloud(
    Map<String, dynamic> payload,
    bool Function() stillAuthorized,
  ) => importaBackupCompletoProtetto(
    payload,
    stillAuthorized: stillAuthorized,
  );

  Future<void> caricaDati({bool allowBackupRecovery = true}) async {
    final loadWatch = Stopwatch()..start();
    final prefsFuture = _prefs();
    final progressJournalRawFuture = _readProgressJournalRaw();
    SharedPreferences? loadedPrefs;
    var raw = await _readSaveBlobFileOnly(_OculumHomePageState.saveKey);
    if (raw == null || raw.isEmpty) {
      loadedPrefs = await prefsFuture;
      raw = await _readSaveBlob(loadedPrefs, _OculumHomePageState.saveKey);
    }
    Map<String, dynamic>? decodedPrimary;
    var primaryDecodedSuccessfully = false;

    if (raw != null && raw.isNotEmpty) {
      oculumProfileMark('save_load_decode');
      try {
        decodedPrimary = await _decodeOculumJsonMap(raw);
        primaryDecodedSuccessfully = true;
      } catch (_) {
        // The protected recovery path below still handles malformed saves.
      }
    }

    // Se il salvataggio principale è vuoto/non significativo ma esiste un backup,
    // ripristina automaticamente il backup prima di inizializzare una scheda vuota.
    if (raw == null ||
        raw.isEmpty ||
        (primaryDecodedSuccessfully &&
            !_saveDataLooksMeaningful(decodedPrimary!) &&
            !_isConfirmedEmptyStore(decodedPrimary))) {
      loadedPrefs ??= await prefsFuture;
      final recovery = await _firstMeaningfulBackupRaw(loadedPrefs);
      if (recovery != null) {
        raw = recovery;
        decodedPrimary = null;
        primaryDecodedSuccessfully = false;
        await _writeSaveBlob(
          loadedPrefs,
          _OculumHomePageState.saveKey,
          recovery,
        );
        await _writeSaveBlob(loadedPrefs, _verifiedSaveKey, recovery);
      }
    }

    if (raw == null || raw.isEmpty) {
      // Preserve an orphan journal before the first full save can clear it.
      await _applyProgressJournal({}, rawFuture: progressJournalRawFuture);
      if (!mounted) return;
      setState(() {
        _prepareCampaignTransition('', replaceStore: true);
        extraTopLevelSaveFields.clear();
        _restorePartyKnowledgeFromSave(const {});
        oculumUsernameController.clear();
        pendingOculumFriendRequests.clear();
        sentOculumFriendRequests.clear();
        blockedOculumFriends.clear();
        campagneOculum.clear();
        _startEmptyCampaign(name: 'Campagna principale');
        salvataggioBloccatoPerErrore = false;
        ultimoErroreCaricamentoSalvataggio = '';
        salvataggioRevisione = 0;
        salvataggioFallimentiConsecutivi = 0;
        ultimoSalvataggioCompletatoAt = null;
        ultimoSalvataggioFirma = '';
        datiCaricati = true;
      });
      _startLocalSearch(fresh: true);

      return;
    }

    try {
      final data = decodedPrimary ?? await _decodeOculumJsonMap(raw);
      await _applyProgressJournal(data, rawFuture: progressJournalRawFuture);
      final loadedRevision = readIntValue(data['saveRevision']);

      if (!mounted) return;
      setState(() {
        _prepareCampaignTransition('', replaceStore: true);
        _memorizzaCampiTopLevelSconosciuti(data);
        // A pre-multiScheda save becomes a sheet. The local marker must stay
        // in extraTopLevelSaveFields and never be copied into that sheet.
        data.remove(_progressGenerationKey);
        _restorePartyKnowledgeFromSave(data);
        masterBlindSpots.clear();
        if (data['masterBlindSpots'] is Map) {
          for (final entry in (data['masterBlindSpots'] as Map).entries) {
            if (entry.value is Map) {
              masterBlindSpots['${entry.key}'] = Map<String, dynamic>.from(
                entry.value,
              );
            }
          }
        }
        schedePersonaggio.clear();
        occhiCaduti
          ..clear()
          ..addAll(
            (data['occhiCaduti'] is List
                    ? data['occhiCaduti'] as List
                    : const [])
                .whereType<Map>()
                .map((x) => Map<String, dynamic>.from(x)),
          );
        campagneOculum.clear();
        activeCampaignId = '${data['activeCampaignId'] ?? ''}';
        masterKickRequiresConfirmation = readBoolValue(
          data['masterKickRequiresConfirmation'],
          fallback: true,
        );
        masterEnemyFullSheetVisibility = readBoolValue(
          data['masterEnemyFullSheetVisibility'],
        );
        masterPublicDiceVisible = readBoolValue(
          data['masterPublicDiceVisible'],
        );
        masterAskPublicDiceConfirmation = readBoolValue(
          data['masterAskPublicDiceConfirmation'],
          fallback: true,
        );

        if (data['campaigns'] is List) {
          campagneOculum.addAll(
            (data['campaigns'] as List)
                .whereType<Map>()
                .map(_copyCampaignWithShieldLimit),
          );
          oculumUsernameController.text = '${data['oculumUsername'] ?? ''}';
          amiciOculum
            ..clear()
            ..addAll(
              ((data['oculumFriends'] ?? []) as List).whereType<Map>().map(
                (x) => Map<String, dynamic>.from(x),
              ),
            );
          pendingOculumFriendRequests
            ..clear()
            ..addAll(
              ((data['oculumFriendRequests'] ?? []) as List)
                  .whereType<Map>()
                  .map((x) => Map<String, dynamic>.from(x)),
            );
          sentOculumFriendRequests
            ..clear()
            ..addAll(
              ((data['oculumSentFriendRequests'] ?? []) as List)
                  .whereType<Map>()
                  .map((x) => Map<String, dynamic>.from(x)),
            );
          blockedOculumFriends
            ..clear()
            ..addAll(
              ((data['blockedOculumFriends'] ?? []) as List)
                  .whereType<Map>()
                  .map((x) => Map<String, dynamic>.from(x)),
            );

          if (campagneOculum.isEmpty) {
            campagneOculum.add(campaignFromLegacyData(data));
          }

          if (activeCampaignId.isEmpty ||
              !campagneOculum.any(
                (x) => '${x['id'] ?? ''}' == activeCampaignId,
              )) {
            activeCampaignId =
                '${campagneOculum.first['id'] ?? generateCampaignId()}';
          }

          final activeCampaign = campagneOculum.firstWhere(
            (x) => '${x['id'] ?? ''}' == activeCampaignId,
            orElse: () => campagneOculum.first,
          );
          // Le release anteriori agli Occhi per campagna avevano talvolta
          // solo il blocco top-level aggiornato. Non lasciare che uno
          // snapshot di campagna vecchio/vuoto li faccia sparire al riavvio.
          activeCampaign['occhiCaduti'] = oculumFallenEyesMergeForCampaignLoad(
            campaignEyes: activeCampaign['occhiCaduti'],
            activeEyes: occhiCaduti,
          );
          loadCampaignSnapshot(activeCampaign);
        } else if (data['multiScheda'] == true &&
            data['schedePersonaggio'] is List) {
          final campaign = campaignFromLegacyData(data);
          campagneOculum.add(campaign);
          activeCampaignId = '${campaign['id'] ?? generateCampaignId()}';
          oculumUsernameController.text = '${data['oculumUsername'] ?? ''}';
          loadCampaignSnapshot(campaign);
          amiciOculum
            ..clear()
            ..addAll(
              ((data['oculumFriends'] ?? []) as List).whereType<Map>().map(
                (x) => Map<String, dynamic>.from(x),
              ),
            );
          pendingOculumFriendRequests
            ..clear()
            ..addAll(
              ((data['oculumFriendRequests'] ?? []) as List)
                  .whereType<Map>()
                  .map((x) => Map<String, dynamic>.from(x)),
            );
          sentOculumFriendRequests
            ..clear()
            ..addAll(
              ((data['oculumSentFriendRequests'] ?? []) as List)
                  .whereType<Map>()
                  .map((x) => Map<String, dynamic>.from(x)),
            );
          blockedOculumFriends
            ..clear()
            ..addAll(
              ((data['blockedOculumFriends'] ?? []) as List)
                  .whereType<Map>()
                  .map((x) => Map<String, dynamic>.from(x)),
            );
        } else {
          final campaign = campaignFromLegacyData(data);
          campagneOculum.add(campaign);
          activeCampaignId = '${campaign['id'] ?? generateCampaignId()}';
          oculumUsernameController.text = '${data['oculumUsername'] ?? ''}';
          loadCampaignSnapshot(campaign);
          amiciOculum.clear();
          pendingOculumFriendRequests.clear();
          sentOculumFriendRequests.clear();
          blockedOculumFriends.clear();
        }

        if (schedePersonaggio.isEmpty) {
          schedePersonaggio.add(statoVuotoPersonaggio());
        }

        if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
          schedaCorrente = 0;
        }

        final repairedEyes = repairMissingFallenEyeSheets();
        caricaStatoDaJson(schedePersonaggio[schedaCorrente]);
        _restorePersonalMarketSettings(data);
        if (repairedEyes > 0) {
          aggiungiLog(
            'Ripristinate $repairedEyes schede di Occhi dei Caduti già evocati, senza nuovi costi o ricompense.',
          );
        }
        assicuraTagSchede();
        saveActiveCampaignInMemory();
        assicuraAmiciOculum();
        salvataggioBloccatoPerErrore = false;
        ultimoErroreCaricamentoSalvataggio = '';
        salvataggioRevisione = readIntValue(data['saveRevision']);
        salvataggioFallimentiConsecutivi = 0;
        ultimoSalvataggioCompletatoAt = DateTime.tryParse(
          '${data['savedAt'] ?? ''}',
        );
        ultimoSalvataggioFirma =
            '${raw!.length}:${data['saveRevision'] ?? salvataggioRevisione}';
        ultimoSalvataggioContenutoFirma = '';
        datiCaricati = true;
      });
      _startLocalSearch(fresh: false);

      ultimoRawSalvataggioConfermato = raw;
      scheduleOculiathDamageDrain();
      schedulePiovraGripTicks();
      oculumProfileMark('save_load_first_frame_ready');
      if (kDebugMode || kProfileMode) {
        debugPrint(
          'Oculum first-frame load: ${raw.length} chars loaded in '
          '${loadWatch.elapsedMilliseconds} ms.',
        );
      }
      _schedulePostLoadMaintenance(
        prefsFuture: prefsFuture,
        data: data,
        raw: raw,
        loadedRevision: loadedRevision,
        loadWatch: loadWatch,
      );
    } catch (error, stackTrace) {
      debugPrint('Errore caricamento salvataggio Oculum: $error');
      debugPrint('$stackTrace');

      // A valid JSON save can fail because of an application regression.
      // Keep that save intact rather than replacing it with an older backup.
      if (allowBackupRecovery && !primaryDecodedSuccessfully) {
        loadedPrefs ??= await prefsFuture;
        final recovery = await _firstMeaningfulBackupRaw(
          loadedPrefs,
          exclude: raw,
        );
        if (recovery != null) {
          await _writeSaveBlob(
            loadedPrefs,
            _OculumHomePageState.saveKey,
            recovery,
          );
          await _writeSaveBlob(loadedPrefs, _verifiedSaveKey, recovery);
          return caricaDati(allowBackupRecovery: false);
        }
      }

      if (!mounted) return;
      setState(() {
        extraTopLevelSaveFields.clear();
        _restorePartyKnowledgeFromSave(const {});
        oculumUsernameController.clear();
        pendingOculumFriendRequests.clear();
        sentOculumFriendRequests.clear();
        blockedOculumFriends.clear();
        campagneOculum.clear();
        _startEmptyCampaign(name: 'Campagna principale');
        salvataggioBloccatoPerErrore = true;
        salvataggioFallimentiConsecutivi++;
        ultimoErroreCaricamentoSalvataggio =
            'Il salvataggio vecchio non è stato caricato, ma NON è stato cancellato né sovrascritto. Errore: $error';
        risultato = ultimoErroreCaricamentoSalvataggio;
        aggiungiLog(risultato);
        datiCaricati = true;
      });
    }
  }

  Future<void> cancellaSalvataggio() async {
    // This is an archive operation, never permission to overwrite an unreadable save.
    if (salvataggioBloccatoPerErrore || salvataggioInChiusura) return;
    if (_hasCampaignRoom && !await _confirmCampaignExit()) return;
    ensureCampaignsReady();
    final original = activeCampaignId;
    final generation = _campaignTransitionToken;
    final account = OculumAuthService.instance.state.userId;
    final service = realtimeService;
    salvaSchedaCorrenteInMemoria();
    saveActiveCampaignInMemory();

    final prefs = await _prefs();
    await _creaBackupDelSalvataggioCorrente(prefs, force: true, preserveAnyData: true);

    if (!mounted ||
        salvataggioBloccatoPerErrore ||
        salvataggioInChiusura ||
        original != activeCampaignId ||
        !identical(generation, _campaignTransitionToken) ||
        account != OculumAuthService.instance.state.userId ||
        !identical(service, realtimeService)) {
      return;
    }

    setState(() {
      // Preserve the ID, so the clock, chest, discoveries and sidebar links
      // continue to belong to the same campaign. Only the new game gets a new ID.
      salvaSchedaCorrenteInMemoria();
      saveActiveCampaignInMemory();
      final archived = campagneOculum.firstWhere((row) => row['id'] == original);
      archived['name'] =
          '${t('Archivio', 'Archive')} - ${activeCampaignName()} - ${DateTime.now().toLocal().toIso8601String().substring(0, 16)}';
      archived['archivedAt'] = DateTime.now().toIso8601String();
      _startEmptyCampaign(name: 'Campagna principale', master: modalitaMaster);

      risultato = t(
        'Campagna archiviata. Ora puoi iniziare con una scheda vuota.',
        'Campaign archived. You can now start with a blank sheet.',
      );

      aggiungiLog(risultato);
    });

    await salvaDatiSoloLocale();
  }

  // =====================================================
  // UTILITY BASE
  // =====================================================

  int leggiNumero(TextEditingController controller) {
    return int.tryParse(controller.text.trim()) ?? 0;
  }

  double leggiDouble(TextEditingController controller) {
    return double.tryParse(controller.text.trim().replaceAll(',', '.')) ?? 0;
  }

  bool isMostro() => tipoSchedaController.text == 'Mostro';

  int clampKarmaTitolo(int valore) {
    if (valore > 0) return 1;
    if (valore < 0) return -1;
    return 0;
  }

  int leggiKarmaTitolo(TextEditingController controller) {
    return clampKarmaTitolo(int.tryParse(controller.text.trim()) ?? 0);
  }

  String nomeSchedaPersonaggio(int index) {
    if (sheetIdentityForgotten(index)) return oculumForgottenCharacterName;
    if (index < 0 || index >= schedePersonaggio.length) {
      return '???';
    }

    if (index == schedaCorrente) {
      final nomeAttuale = nomeController.text.trim();
      return nomeAttuale.isEmpty ? '???' : nomeAttuale;
    }

    final nome = '${schedePersonaggio[index]['nome'] ?? '???'}'.trim();
    return nome.isEmpty ? '???' : nome;
  }

  String chiaveNomeScheda(String value) {
    return cleanUiText(
      value,
    ).trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }

  Set<String> nomiSchedeEsistenti({int? escluso}) {
    final names = <String>{};
    for (int i = 0; i < schedePersonaggio.length; i++) {
      if (i == escluso) continue;
      final key = chiaveNomeScheda('${schedePersonaggio[i]['nome'] ?? ''}');
      if (key.isNotEmpty) names.add(key);
    }
    return names;
  }

  String nomeSchedaImportataUnico(String rawName, Set<String> usedNames) {
    final base = cleanUiText(rawName).trim().isEmpty
        ? t('Scheda importata', 'Imported sheet')
        : cleanUiText(rawName).trim();

    var candidate = base;
    var key = chiaveNomeScheda(candidate);
    if (key.isEmpty) {
      candidate = t('Scheda importata', 'Imported sheet');
      key = chiaveNomeScheda(candidate);
    }

    if (usedNames.add(key)) return candidate;

    candidate = '$base Copy';
    key = chiaveNomeScheda(candidate);
    if (usedNames.add(key)) return candidate;

    var counter = 2;
    while (true) {
      candidate = '$base Copy $counter';
      key = chiaveNomeScheda(candidate);
      if (usedNames.add(key)) return candidate;
      counter++;
    }
  }

  List<Map<String, dynamic>> preparaSchedeImportateUniche(
    Iterable<Map<String, dynamic>> rawSheets,
  ) {
    final usedNames = nomiSchedeEsistenti();
    return rawSheets.map((sheet) {
      final copy = Map<String, dynamic>.from(sheet);
      copy['nome'] = nomeSchedaImportataUnico(
        '${copy['nome'] ?? t('Scheda importata', 'Imported sheet')}',
        usedNames,
      );
      return copy;
    }).toList();
  }

  String tipoSchedaPersonaggio(int index) {
    if (index < 0 || index >= schedePersonaggio.length) {
      return 'Personaggio';
    }

    if (index == schedaCorrente) {
      return tipoSchedaController.text;
    }

    return '${schedePersonaggio[index]['tipoScheda'] ?? 'Personaggio'}';
  }

  Map<String, dynamic> schedaJsonAt(int index) {
    if (index < 0 || index >= schedePersonaggio.length) {
      return statoVuotoPersonaggio(fortunaIniziale: 0);
    }

    if (index == schedaCorrente) {
      return statoCorrenteJson();
    }

    final sheet = schedePersonaggio[index];
    if (sheet.containsKey('scudoCritico')) {
      final count = _sheetPersonalCriticalShields(sheet);
      if (sheet['scudoCritico'] != count && sheet['scudoCritico'] != '$count') {
        return _copySheetWithShieldLimit(sheet);
      }
    }
    return sheet;
  }

  bool assicuraTagSchede() {
    if (schedePersonaggio.isEmpty) return false;

    var changed = false;
    final usati = <String>{};

    for (int i = 0; i < schedePersonaggio.length; i++) {
      final scheda = schedePersonaggio[i];
      var tag = normalizeOculumFriendTag('${scheda['sheetTag'] ?? ''}');

      final nonValido = shouldReplaceSheetTag(
        tag,
        i,
        usati,
        preserveAssignedPrefix:
            readBoolValue(scheda['realtimeSharedSheet']) ||
            '${scheda['sheetAssignmentReceipt'] ?? ''}'.startsWith(
              'assignment-v1:',
            ),
      );

      if (nonValido) {
        tag = generaTagUnicoScheda(i, usati);
        scheda['sheetTag'] = tag;
        scheda['id'] = tag;
        changed = true;
      } else if ('${scheda['sheetTag'] ?? ''}' != tag) {
        scheda['sheetTag'] = tag;
        scheda['id'] = tag;
        changed = true;
      }

      if ('${scheda['id'] ?? ''}'.trim() != tag) {
        scheda['id'] = tag;
        changed = true;
      }

      usati.add(tag.toUpperCase());

      if (!scheda.containsKey('inMasterParty')) {
        scheda['inMasterParty'] = false;
        changed = true;
      }

      if (scheda['inMasterParty'] is! bool) {
        scheda['inMasterParty'] = readBoolValue(scheda['inMasterParty']);
        changed = true;
      }

      if (!scheda.containsKey('countsForPartyStats')) {
        scheda['countsForPartyStats'] = !isEnemySheetAt(i);
        changed = true;
      }

      if (scheda['countsForPartyStats'] is! bool) {
        scheda['countsForPartyStats'] = readBoolValue(
          scheda['countsForPartyStats'],
        );
        changed = true;
      }

      final sideOverride = '${scheda['masterSideOverride'] ?? ''}'.trim();
      if (sideOverride.isNotEmpty &&
          sideOverride != 'enemy' &&
          sideOverride != 'ally' &&
          sideOverride != 'neutral') {
        scheda['masterSideOverride'] = '';
        changed = true;
      }
    }

    return changed;
  }

  String sheetTagAt(int index) {
    if (index < 0 || index >= schedePersonaggio.length) return '---';

    // Whole-roster uniqueness is checked at load/import/create/save. Reading
    // a normalized identity must not scan hundreds of other sheets per tile.
    final sheet = schedePersonaggio[index];
    final tag = '${sheet['sheetTag'] ?? ''}';
    if (tag.isEmpty ||
        '${sheet['id'] ?? ''}' != tag ||
        shouldReplaceSheetTag(
          tag,
          index,
          const <String>{},
          preserveAssignedPrefix:
              readBoolValue(sheet['realtimeSharedSheet']) ||
              '${sheet['sheetAssignmentReceipt'] ?? ''}'.startsWith(
                'assignment-v1:',
              ),
        )) {
      assicuraTagSchede();
    }
    return '${schedePersonaggio[index]['sheetTag'] ?? '---'}';
  }

  bool sheetInMasterPartyAt(int index) {
    if (index < 0 || index >= schedePersonaggio.length) return false;

    if (schedePersonaggio[index]['inMasterParty'] is! bool) {
      assicuraTagSchede();
    }
    return readBoolValue(schedePersonaggio[index]['inMasterParty']);
  }

  bool sheetCountsForPartyStatsAt(int index) {
    if (index < 0 || index >= schedePersonaggio.length) return false;
    if (!sheetInMasterPartyAt(index) || isEnemySheetAt(index)) return false;
    final sheet = schedePersonaggio[index];
    if (!sheet.containsKey('countsForPartyStats')) return true;
    return readBoolValue(sheet['countsForPartyStats']);
  }

  List<int> masterPartyIndexes() {
    assicuraTagSchede();

    final indexes = <int>[];
    for (int i = 0; i < schedePersonaggio.length; i++) {
      if (readBoolValue(schedePersonaggio[i]['inMasterParty'])) indexes.add(i);
    }
    return List<int>.unmodifiable(indexes);
  }

  List<int> partyStatsCountIndexes() {
    assicuraTagSchede();
    final indexes = <int>[];
    for (int i = 0; i < schedePersonaggio.length; i++) {
      final sheet = schedePersonaggio[i];
      if (!readBoolValue(sheet['inMasterParty']) || isEnemySheetAt(i)) {
        continue;
      }
      if (!sheet.containsKey('countsForPartyStats') ||
          readBoolValue(sheet['countsForPartyStats'])) {
        indexes.add(i);
      }
    }
    return List<int>.unmodifiable(indexes);
  }

  Future<void> cambiaConteggioStatsParty(int index, bool value) async {
    if (index < 0 || index >= schedePersonaggio.length) return;
    salvaSchedaCorrenteInMemoria();
    setState(() {
      schedePersonaggio[index]['countsForPartyStats'] = value;
      risultato = value
          ? t(
              '${nomeSchedaPersonaggio(index)} conta per le stats del party.',
              '${nomeSchedaPersonaggio(index)} counts for party stats.',
            )
          : t(
              '${nomeSchedaPersonaggio(index)} non conta per le stats del party.',
              '${nomeSchedaPersonaggio(index)} does not count for party stats.',
            );
      aggiungiLog(risultato);
    });
    await salvaDati();
  }

  Uint8List? immagineSchedaAt(int index) {
    if (index < 0 || index >= schedePersonaggio.length) return null;
    if (index == schedaCorrente) return immaginePersonaggio;

    final raw =
        '${schedePersonaggio[index]['immaginePersonaggioBase64'] ?? ''}';
    if (raw.isEmpty) return null;

    return decodedBase64ImageCached(raw);
  }

  Future<void> cambiaSchedaMasterParty(int index, bool inParty) async {
    if (index < 0 || index >= schedePersonaggio.length) return;

    salvaSchedaCorrenteInMemoria();
    assicuraTagSchede();

    setState(() {
      schedePersonaggio[index]['inMasterParty'] = inParty;
      if (inParty && !isEnemySheetAt(index)) {
        schedePersonaggio[index]['countsForPartyStats'] = true;
      }
      risultato = inParty
          ? 'Scheda aggiunta al party: ${nomeSchedaPersonaggio(index)}.'
          : 'Scheda rimossa dal party: ${nomeSchedaPersonaggio(index)}.';
      aggiungiLog(risultato);
    });

    await salvaDati();
    if (inParty) {
      if (realtimeIsMasterRole) {
        sendRealtimeMasterVisibleTokenAt(index);
      } else {
        sendRealtimeSharedSheetAt(index);
      }
    }
  }

  Future<void> apriSchedaDaParty(int index) async {
    if (index < 0 || index >= schedePersonaggio.length) return;

    await cambiaSchedaPersonaggio(index);
    if (!mounted || schedaCorrente != index) return;

    setState(() {
      paginaCorrente = 0;
      mostraPartyScheda = true;
      _expandedFunctionSections.add('sheet_party');
    });
  }

  void aggiungiLog(String testo) {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final ss = now.second.toString().padLeft(2, '0');

    logEventi.insert(0, '[$hh:$mm:$ss] $testo');

    if (logEventi.length > 250) {
      logEventi.removeRange(250, logEventi.length);
    }
  }

  void pulisciLog() {
    setState(() {
      logEventi.clear();
      risultato = t('Log cancellato.', 'Log cleared.');
    });

    programmaSalvataggio();
  }

  void _restorePersonalMarketSettings(Map<String, dynamic> data) {
    for (final (target, key) in [
      (personalMarketScopes, 'personalMarketScopes'),
      (personalMarketPending, 'personalMarketPending'),
      (privateMasterMarkets, 'privateMasterMarkets'),
    ]) {
      final raw = data[key];
      if (raw is Map) {
        target
          ..clear()
          ..addAll({
            for (final e in raw.entries)
              if (e.value is Map)
                '${e.key}': Map<String, dynamic>.from(e.value as Map),
          });
      }
    }
    personalMarketLocalOrbArgb = readIntValue(
      data['personalMarketLocalOrbArgb'],
      fallback: personalMarketLocalOrbArgb,
    ).clamp(0, 0xffffffff);
    final name = data['realtimeName'];
    if (name is String) realtimeNameController.text = name;
  }

  Map<String, dynamic> catturaImpostazioniGlobali() {
    return <String, dynamic>{
      'liveEncounterSnapshot': Map<String, dynamic>.from(
        realtimeVisibleInitiativeSnapshot,
      ),
      'liveEncounterSnapshots': realtimeEncounterSnapshots
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
      'liveEncounterSelectedId': realtimeSelectedEncounterId,
      'homeArtworkChoice': homeArtworkChoice,
      'onlinePermissionRequests': {
        for (final e in onlinePermissionRequests.entries)
          e.key: Map<String, dynamic>.from(e.value),
      },
      'combatDiscoveries': {
        for (final e in combatDiscoveries.entries)
          e.key: Map<String, dynamic>.from(e.value),
      },
      'partyChestCampaigns': {
        for (final e in partyChestCampaigns.entries)
          e.key: Map<String, dynamic>.from(e.value),
      },
      'personalMarketScopes': {
        for (final e in personalMarketScopes.entries)
          e.key: Map<String, dynamic>.from(e.value),
      },
      'personalMarketPending': {
        for (final e in personalMarketPending.entries)
          e.key: Map<String, dynamic>.from(e.value),
      },
      'privateMasterMarkets': {
        for (final e in privateMasterMarkets.entries)
          e.key: Map<String, dynamic>.from(e.value),
      },
      'personalMarketLocalOrbArgb': personalMarketLocalOrbArgb,
      'partyChestPending': {
        for (final e in partyChestPending.entries)
          e.key: Map<String, dynamic>.from(e.value),
      },
      'monsterBookPartyDiscoveries': {
        for (final e in monsterBookPartyDiscoveries.entries)
          e.key: Map<String, dynamic>.from(e.value),
      },
      'onlineCombatRequests': {
        for (final e in onlineCombatRequests.entries)
          e.key: Map<String, dynamic>.from(e.value),
      },
      'trustedCoMasterTags': trustedCoMasterTags.toList(),
      'linguaInglese': linguaInglese,
      'tutorialCompletato': tutorialCompletato,
      'modalitaDesktop': modalitaDesktop,
      'modalitaMaster': modalitaMaster,
      'coMasterCanSetCoMaster': coMasterCanSetCoMaster,
      'coMasterCanEditSheets': coMasterCanEditSheets,
      'masterKickRequiresConfirmation': masterKickRequiresConfirmation,
      'masterEnemyFullSheetVisibility': masterEnemyFullSheetVisibility,
      'masterPublicDiceVisible': masterPublicDiceVisible,
      'masterAskPublicDiceConfirmation': masterAskPublicDiceConfirmation,
      'relayAutoReconnect': relayAutoReconnect,
      'relayServerUrl': relayServerController.text,
      'relayRoomCode': relayRoomController.text,
      'realtimeRoom': realtimeRoomController.text,
      'realtimeName': realtimeNameController.text,
      'mapMode': mapMode,
      'mapImagePath': mapImagePath,
      'mapImageName': mapImageName,
      'mapUrl': mapUrlController.text,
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
          .toList(),
      'vttState': captureVttStateJson(),
      'diceAmount': diceAmountController.text,
      'diceModifier': diceModifierController.text,
      'unlockedColorThemeIds': unlockedColorThemeIds.toList()..sort(),
    };
  }

  void ripristinaImpostazioniGlobali(Map<String, dynamic> globali) {
    if (globali['liveEncounterSnapshot'] is Map) {
      realtimeVisibleInitiativeSnapshot = Map<String, dynamic>.from(
        globali['liveEncounterSnapshot'] as Map,
      );
      realtimeEncounterSnapshots =
          (globali['liveEncounterSnapshots'] as List? ?? const [])
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
      realtimeSelectedEncounterId =
          '${globali['liveEncounterSelectedId'] ?? ''}';
      if (realtimeService?.isConnected == true && !realtimeIsMasterRole) {
        syncCurrentSheetEncounterTurn();
      }
    }
    linguaInglese = readBoolValue(globali['linguaInglese']);
    tutorialCompletato = readBoolValue(globali['tutorialCompletato']);
    homeArtworkChoice =
        oculumHomeArtworkChoices.containsKey(globali['homeArtworkChoice'])
        ? '${globali['homeArtworkChoice']}'
        : '';
    modalitaDesktop =
        oculumDesktopRequestedAtLaunch ||
        (globali.containsKey('modalitaDesktop')
            ? readBoolValue(globali['modalitaDesktop'])
            : !kIsWeb && defaultTargetPlatform == TargetPlatform.windows);
    modalitaMaster = readBoolValue(globali['modalitaMaster']);
    onlinePermissionRequests.clear();
    combatDiscoveries.clear();
    if (globali['combatDiscoveries'] is Map) {
      for (final e in (globali['combatDiscoveries'] as Map).entries) {
        if (e.value is Map) {
          combatDiscoveries['${e.key}'] = Map<String, dynamic>.from(
            e.value as Map,
          );
        }
      }
    }
    for (final pair in [
      (partyChestCampaigns, 'partyChestCampaigns'),
      (partyChestPending, 'partyChestPending'),
    ]) {
      pair.$1.clear();
      final raw = globali[pair.$2];
      if (raw is Map) {
        for (final e in raw.entries) {
          if (e.value is Map) {
            pair.$1['${e.key}'] = Map<String, dynamic>.from(e.value as Map);
          }
        }
      }
    }
    _restorePersonalMarketSettings(globali);
    monsterBookPartyDiscoveries.clear();
    if (globali['monsterBookPartyDiscoveries'] is Map) {
      for (final e in (globali['monsterBookPartyDiscoveries'] as Map).entries) {
        if (e.value is Map) {
          monsterBookPartyDiscoveries['${e.key}'] = Map<String, dynamic>.from(
            e.value as Map,
          );
        }
      }
    }
    onlineCombatRequests.clear();
    final savedCombat = globali['onlineCombatRequests'];
    if (savedCombat is Map) {
      // This is the in-memory session snapshot. As in combat event delivery,
      // retire the oldest completed records first, never a pending attack.
      var excess = savedCombat.length - 200;
      for (final entry in savedCombat.entries) {
        final request = entry.value;
        if (request is! Map) continue;
        if (excess > 0 && request['status'] != 'pending') {
          excess--;
          continue;
        }
        onlineCombatRequests['${entry.key}'] = Map<String, dynamic>.from(request);
      }
    }
    final savedRequests = globali['onlinePermissionRequests'];
    if (savedRequests is Map) {
      for (final entry in savedRequests.entries) {
        if (entry.value is Map) {
          onlinePermissionRequests['${entry.key}'] = Map<String, dynamic>.from(
            entry.value as Map,
          );
        }
      }
    }
    trustedCoMasterTags.clear();
    final savedTrusted = globali['trustedCoMasterTags'];
    if (savedTrusted is List) {
      trustedCoMasterTags.addAll(savedTrusted.whereType<String>());
    }
    coMasterCanSetCoMaster = readBoolValue(globali['coMasterCanSetCoMaster']);
    coMasterCanEditSheets = readBoolValue(globali['coMasterCanEditSheets']);
    masterKickRequiresConfirmation = readBoolValue(
      globali['masterKickRequiresConfirmation'],
      fallback: true,
    );
    masterEnemyFullSheetVisibility = readBoolValue(
      globali['masterEnemyFullSheetVisibility'],
    );
    masterPublicDiceVisible = readBoolValue(globali['masterPublicDiceVisible']);
    masterAskPublicDiceConfirmation = readBoolValue(
      globali['masterAskPublicDiceConfirmation'],
      fallback: true,
    );
    relayAutoReconnect = readBoolValue(
      globali['relayAutoReconnect'],
      fallback: true,
    );
    relayServerController.text = '${globali['relayServerUrl'] ?? ''}';
    relayRoomController.text = '${globali['relayRoomCode'] ?? ''}';
    relayRoomCode = relayRoomController.text.trim().toUpperCase();
    realtimeRoomController.text =
        '${globali['realtimeRoom'] ?? realtimeRoomController.text}';
    mapMode = '${globali['mapMode'] ?? mapMode}' == 'online'
        ? 'online'
        : 'image';
    mapImagePath = '${globali['mapImagePath'] ?? ''}';
    mapImageName = '${globali['mapImageName'] ?? ''}';
    mapUrlController.text = '${globali['mapUrl'] ?? mapUrlController.text}';
    mapNotesController.text =
        '${globali['mapNotes'] ?? mapNotesController.text}';
    mapSaveSession = readBoolValue(globali['mapSaveSession']);
    mapSessionChoiceAsked = readBoolValue(globali['mapSessionChoiceAsked']);
    mapPlayersCanManageOwnToken = readBoolValue(
      globali['mapPlayersCanManageOwnToken'],
      fallback: true,
    );
    mapTokenSizeController.text =
        '${globali['mapTokenSize'] ?? mapTokenSizeController.text}';
    mapWidthMetersController.text =
        '${globali['mapWidthMeters'] ?? mapWidthMetersController.text}';
    mapHeightMetersController.text =
        '${globali['mapHeightMeters'] ?? mapHeightMetersController.text}';
    mapFreeTokenMovementController.text =
        '${globali['mapFreeTokenMovement'] ?? mapFreeTokenMovementController.text}';
    mapTokenSheetIndex = readIntValue(globali['mapTokenSheetIndex']);
    final savedMapTokens = globali['localMapTokens'];
    localMapTokens
      ..clear()
      ..addAll(
        (savedMapTokens is List ? savedMapTokens : const [])
            .whereType<Map>()
            .map((token) => Map<String, dynamic>.from(token)),
      );
    restoreVttStateFromJson(globali['vttState'], legacy: globali);
    diceAmountController.text =
        '${globali['diceAmount'] ?? diceAmountController.text}';
    diceModifierController.text =
        '${globali['diceModifier'] ?? diceModifierController.text}';
    final unlockedThemesRaw = globali['unlockedColorThemeIds'];
    unlockedColorThemeIds
      ..clear()
      ..add('classic_reliquary')
      ..addAll(
        (unlockedThemesRaw is List ? unlockedThemesRaw : const [])
            .map((id) => '$id')
            .where((id) => colorPresets.any((preset) => preset.id == id)),
      );
  }

  // =====================================================
  // SCHEDE MULTIPLE
  // =====================================================

  InventoryItem? starterArmorForNewSheet(Random random) {
    // È una possibilità, non un equipaggiamento obbligatorio: le nuove
    // schede restano giocabili anche senza tutorial e senza oggetti iniziali.
    if (random.nextInt(3) != 0) return null;
    if (random.nextBool()) {
      return InventoryItem(
        nome: 'Armatura del Combattente',
        peso: 4.5,
        quantita: 1,
        note:
            'Iniziale: +2 Difesa, +1 Danno, +5 Scudo. Quando il suo Scudo d integrità si spezza ottieni +200% danni per 2 turni.',
        protegge: true,
        equipaggiata: true,
        bonusDanno: 1,
        bonusDifesa: 2,
        bonusScudo: 5,
        // Attiva il tracciamento dell'integrità senza aggiungere bonus fissi.
        effettoIntegritaScudo: '@Difesa+0',
        scudoIntegritaCorrente: 5,
      );
    }
    return InventoryItem(
      nome: 'Armatura Protettiva',
      peso: 5.5,
      quantita: 1,
      note: 'Iniziale: +3 Difesa, +6 Scudo e Scudo di Salvataggio.',
      protegge: true,
      equipaggiata: true,
      bonusDifesa: 3,
      bonusScudo: 6,
      buff: '@saveShield+6',
      effettoIntegritaScudo: '@Difesa+0',
      scudoIntegritaCorrente: 6,
    );
  }

  Future<void> creaNuovaSchedaPersonaggio({
    String nome = '???',
    String tipo = 'Personaggio',
    int livello = 0,
    int grado = 0,
    bool aggiungiAlMasterParty = false,
    String summonOwnerTag = '',
    bool masterOnlyDraft = false,
    bool prepareRite = false,
  }) async {
    salvaSchedaCorrenteInMemoria();
    final globali = catturaImpostazioniGlobali();
    var starterName = '';

    setState(() {
      final nuovaScheda = statoVuotoPersonaggio(
        nome: nome,
        tipo: tipo,
        livello: livello,
        grado: grado,
      );
      nuovaScheda['inMasterParty'] = aggiungiAlMasterParty;
      if (masterOnlyDraft) nuovaScheda[_oculumMasterOnlyDraft] = true;

      schedePersonaggio.add(nuovaScheda);
      assicuraTagSchede();

      schedaCorrente = schedePersonaggio.length - 1;
      if (summonOwnerTag.isNotEmpty) {
        registerSummonSheetPlacement(schedaCorrente, summonOwnerTag);
      }
      caricaStatoDaJson(schedePersonaggio[schedaCorrente]);
      ripristinaImpostazioniGlobali(globali);

      if (prepareRite && tipo == 'Personaggio' && !oculusModActive &&
          !masterOnlyDraft && summonOwnerTag.isEmpty) {
        planarState[_ritePending] = true;
      } else if (tipo.toLowerCase() == 'personaggio') {
        final starter = starterArmorForNewSheet(Random.secure());
        if (starter != null) {
          inventario.add(starter);
          applicaScudoItemAttuale(starter, 1);
          starterName = starter.nome;
          if (starter.nome == 'Armatura Protettiva') {
            scudoSalvataggioAttivo = true;
          }
        }
      }

      if (isMostro()) {
        currentHpController.text = maxHp().toString();
      }

      aggiornaGradoAutomatico();

      risultato = starterName.isEmpty
          ? t(
              'Nuova scheda creata: $nome ($tipo).',
              'New sheet created: $nome ($tipo).',
            )
          : t(
              'Nuova scheda creata: $nome ($tipo). Hai ricevuto $starterName.',
              'New sheet created: $nome ($tipo). You received $starterName.',
            );

      aggiungiLog(risultato);
    });

    await salvaDati();
  }

  Future<void> mostraMenuSchedaPersonaggio({
    required int index,
    required Offset position,
  }) async {
    if (index < 0 || index >= schedePersonaggio.length) return;

    final choice = await showMenu<String>(
      context: context,
      color: const Color(0xFF10121A),
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy,
        position.dx,
        position.dy,
      ),
      items: [
        const PopupMenuItem<String>(
          value: 'organize',
          child: Text('Cartelle e spostamento…'),
        ),
        PopupMenuItem<String>(
          value: 'copy',
          child: Row(
            children: [
              Icon(Icons.copy, color: primaryColor, size: 18),
              const SizedBox(width: 10),
              Text(t('Copia', 'Copy')),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'rename',
          child: Row(
            children: [
              Icon(Icons.edit, color: primaryColor, size: 18),
              const SizedBox(width: 10),
              Text(t('Rinomina', 'Rename')),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'send_full_realtime',
          enabled: realtimeService?.isConnected == true,
          child: Row(
            children: [
              Icon(
                Icons.send_to_mobile,
                color: realtimeService?.isConnected == true
                    ? primaryColor
                    : Colors.grey,
                size: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  t(
                    'Condividi con amici e Master Realtime',
                    'Share with friends and Realtime Master',
                  ),
                ),
              ),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'delete',
          enabled: schedePersonaggio.length > 1,
          child: Row(
            children: [
              Icon(
                Icons.delete_outline,
                color: schedePersonaggio.length > 1
                    ? tertiaryColor
                    : Colors.grey,
                size: 18,
              ),
              const SizedBox(width: 10),
              Text(t('Elimina', 'Delete')),
            ],
          ),
        ),
      ],
    );

    if (!mounted || choice == null) return;

    if (choice == 'organize') {
      await showSheetFolderMoveMenu(index);
    } else if (choice == 'copy') {
      await duplicaSchedaPersonaggio(index);
    } else if (choice == 'rename') {
      await rinominaSchedaPersonaggio(index);
    } else if (choice == 'send_full_realtime') {
      await sendRealtimeFullSheetToFriendsAndPartyAt(index);
    } else if (choice == 'delete') {
      await eliminaSchedaPersonaggio(index);
    }
  }

  Future<void> rinominaSchedaPersonaggio(int index) async {
    if (index < 0 || index >= schedePersonaggio.length) return;

    salvaSchedaCorrenteInMemoria();

    final controller = TextEditingController(
      text: nomeSchedaPersonaggio(index),
    );
    final nuovoNome = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF10121A),
          title: Text(
            t('Rinomina scheda', 'Rename sheet'),
            style: TextStyle(color: primaryColor),
          ),
          content: TextField(
            controller: controller,
            autofocus: true,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              labelText: t('Nome', 'Name'),
              labelStyle: TextStyle(color: primaryColor),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(
                  color: primaryColor.withValues(alpha: 0.45),
                ),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: tertiaryColor),
              ),
            ),
            onSubmitted: (value) => Navigator.pop(context, value.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t('Annulla', 'Cancel')),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: Text(t('Salva', 'Save')),
            ),
          ],
        );
      },
    );
    controller.dispose();

    final clean = cleanUiText(nuovoNome ?? '').trim();
    if (clean.isEmpty) return;

    setState(() {
      schedePersonaggio[index]['nome'] = clean;
      if (index == schedaCorrente) {
        nomeController.text = clean;
      }
      risultato = t('Scheda rinominata: $clean.', 'Sheet renamed: $clean.');
      aggiungiLog(risultato);
    });

    await salvaDati();
  }

  Future<void> duplicaSchedaCorrente() async {
    await duplicaSchedaPersonaggio(schedaCorrente);
  }

  Future<void> duplicaSchedaPersonaggio(int index) async {
    if (!requireConfirmedSheetRoll()) return;
    if (index < 0 || index >= schedePersonaggio.length) return;

    salvaSchedaCorrenteInMemoria();
    final globali = catturaImpostazioniGlobali();
    final sourceName = nomeSchedaPersonaggio(index);
    final copy =
        oculumCopyJsonTree(schedePersonaggio[index]) as Map<String, dynamic>;

    for (final key in const <String>[
      'id',
      'sheetTag',
      'realtimeSharedSheet',
      'realtimeSourceKey',
      'realtimeSourceSheetTag',
      'realtimeOwnerTag',
      'realtimeOwnerName',
      'realtimeCampaignId',
      'realtimeCampaignName',
      'realtimeSharedAt',
      'realtimeReceivedAt',
      'realtimeLocalSheetTag',
      'realtimeDirtyLocal',
      'realtimeDirtyAt',
      'realtimeOwnerEditSequence',
      'realtimeOwnerEditRoom',
      'realtimeOwnerEditFieldSequences',
      'claimedEncounterRewardIds',
      'firstKillPending',
      'firstKillRolls',
      'firstDefeatExperienceHistory',
      'runicOpenUsedEncounter',
      'experienceFamilyId',
      'subtraitRollUseCounts',
      'dustLastFightEnemyStats',
      'localUpdatedAt',
      'realtimeRestrictedByMaster',
      'realtimeReadOnlyByMaster',
      'publicTokenSide',
      'publicInitiativeBase',
      'publicInitiativeTotal',
      'publicInitiativeRollHidden',
      'realtimeCoMaster',
      'realtimeShareWithFriends',
    ]) {
      copy.remove(key);
    }

    copy['nome'] = t('Copia di $sourceName', 'Copy of $sourceName');
    copy['inMasterParty'] = false;
    copy['masterSideOverride'] = '';

    setState(() {
      schedePersonaggio.add(copy);
      assicuraTagSchede();
      schedaCorrente = schedePersonaggio.length - 1;
      caricaStatoDaJson(schedePersonaggio[schedaCorrente]);
      ripristinaImpostazioniGlobali(globali);
      risultato = t(
        'Scheda duplicata: ${nomeSchedaPersonaggio(schedaCorrente)}.',
        'Sheet duplicated: ${nomeSchedaPersonaggio(schedaCorrente)}.',
      );
      aggiungiLog(risultato);
    });

    await salvaDati();
  }

  Future<void> cambiaSchedaPersonaggio(
    int index, {
    Future<void> Function()? onActivated,
  }) async {
    final monsterDefense = _monsterControl[this];
    if (monsterDefense != null &&
        monsterDefense.anchor.campaignTransition == _campaignTransitionToken) {
      final destination = sheetTagAt(index);
      await monsterDefense.done.future;
      if (!mounted ||
          monsterDefense.anchor.campaignTransition != _campaignTransitionToken ||
          sheetTagAt(index) != destination) {
        return;
      }
    }
    final piovraDamage = _piovraRemoteDamage[this];
    if (piovraDamage != null) await piovraDamage;
    if (!mounted) return;
    if (index < 0 || index >= schedePersonaggio.length) return;
    if (index == schedaCorrente) return;
    if (!requireConfirmedSheetRoll()) return;

    _revokeOutgoingAttackReviews();
    _syncControlledFightVitals();
    // The next sheet cancels the shared timer. Flush the outgoing fighter
    // first so rapid switches do not lose an unsent change to its pools.
    if ((realtimeSheetShareDebounceTimer?.isActive ?? false) &&
        _shareCurrentFightVitals) {
      realtimeSheetShareDebounceTimer?.cancel();
      unawaited(sendRealtimeSheetToStaffAt(schedaCorrente));
    }
    salvaSchedaCorrenteInMemoria();
    final globali = catturaImpostazioniGlobali();

    setState(() {
      schedaCorrente = index;
      caricaStatoDaJson(schedePersonaggio[schedaCorrente]);
      ripristinaImpostazioniGlobali(globali);

      risultato = t(
        'Scheda caricata: ${nomeSchedaPersonaggio(index)}',
        'Sheet loaded: ${nomeSchedaPersonaggio(index)}',
      );

      aggiungiLog('Scheda caricata: ${nomeSchedaPersonaggio(index)}.');
    });

    // The active tag is part of the Realtime Presence identity.  Refresh it
    // as soon as the player changes sheet, while the owned tag list keeps
    // combat delivery valid during the short Presence update window.
    if (realtimeService?.isConnected == true) {
      selectSharedEncounterForCurrentSheet();
      refreshRealtimeRolePresence();
      if (!readBoolValue(schedePersonaggio[index]['realtimeSharedSheet'])) {
        sendRealtimeCurrentSheetToStaff(immediate: true);
        unawaited(sendRealtimeActiveSheetToStaff());
      } else if (realtimeIsMasterRole) {
        final sourceTag =
            '${schedePersonaggio[index]['realtimeSourceSheetTag'] ?? ''}';
        if (sourceTag.isNotEmpty) {
          unawaited(
            realtimeService!.requestSharedSheetsConfirmed(
              targetSheetTag: sourceTag,
            ),
          );
        }
      }
    }

    await Future.wait<void>([
      salvaDati(),
      if (onActivated != null) onActivated(),
    ], eagerError: true);
  }

  Future<void> eliminaSchedaCorrente() async {
    await eliminaSchedaPersonaggio(schedaCorrente);
  }

  Future<void> eliminaSchedaPersonaggio(int index) async {
    if (index < 0 || index >= schedePersonaggio.length) return;
    if (!requireConfirmedSheetRoll()) return;

    if (schedePersonaggio.length <= 1) {
      setState(() {
        risultato = t(
          'Non puoi eliminare l’unica scheda rimasta.',
          'You cannot delete the only remaining sheet.',
        );
      });

      return;
    }

    salvaSchedaCorrenteInMemoria();
    await _archiveDiaryForSheetBeforeRemoval(index);

    final nomeEliminato = nomeSchedaPersonaggio(index);
    final globali = catturaImpostazioniGlobali();

    setState(() {
      schedePersonaggio.removeAt(index);

      if (schedaCorrente >= schedePersonaggio.length) {
        schedaCorrente = schedePersonaggio.length - 1;
      } else if (index < schedaCorrente) {
        schedaCorrente -= 1;
      }

      caricaStatoDaJson(schedePersonaggio[schedaCorrente]);
      ripristinaImpostazioniGlobali(globali);

      risultato = t(
        'Scheda eliminata: $nomeEliminato',
        'Sheet deleted: $nomeEliminato',
      );

      aggiungiLog('Scheda eliminata: $nomeEliminato.');
    });

    await salvaDati();
  }

  Map<String, int> balancedQuickSheetStats(
    String tipo, {
    bool forceEnemyProfile = false,
    int level = 0,
    int grade = 0,
    String description = '',
  }) {
    final party = partyStatsCountIndexes();
    final source = party.isEmpty ? <int>[schedaCorrente] : party;
    final countedMembers = max(1, party.length).toInt();
    const keys = ['resilienza', 'volonta', 'materia', 'oculum'];
    final rng = Random();
    final rareRoll = rng.nextInt(100);
    final mode = rareRoll < 18
        ? 'strongest'
        : rareRoll >= 98
        ? 'weakest'
        : 'average';
    final diff = normalizedCampaignDifficulty();
    var multiplier = switch (diff) {
      'oculum' => 1.35,
      'difficile' => 1.22,
      'facile' => 0.90,
      _ => 1.12,
    };
    final lowerType = tipo.toLowerCase();
    if (lowerType.contains('alleato') && !forceEnemyProfile) {
      multiplier = min(multiplier, 0.98);
    } else if (lowerType.contains('boss')) {
      multiplier += lowerType.contains('mini') ? 0.18 : 0.32;
    } else if (forceEnemyProfile ||
        lowerType.contains('mostro') ||
        lowerType.contains('npc')) {
      multiplier += 0.10;
    }

    final result = <String, int>{};
    for (final key in keys) {
      final values = [
        for (final index in source) max(0, sheetIntValueAt(index, key)),
      ];
      final base = switch (mode) {
        'strongest' => values.reduce((a, b) => max(a, b)),
        'weakest' => values.reduce((a, b) => min(a, b)),
        _ => (values.reduce((a, b) => a + b) / values.length).round(),
      };
      result[key] = max(0, (base * multiplier).round());
    }
    if (forceEnemyProfile || isEnemyTypeName(tipo)) {
      List<int> partyValues(String key, int fallback) {
        final values = [
          for (final index in source) max(0, sheetIntValueAt(index, key)),
        ].where((value) => value > 0).toList();
        if (values.isEmpty) values.add(max(1, fallback));
        return values;
      }

      int average(List<int> values) =>
          max(1, (values.reduce((a, b) => a + b) / values.length).round());

      int rollBetween(int low, int high) {
        final a = max(1, low);
        final b = max(a, high);
        return a + rng.nextInt(b - a + 1);
      }

      final resValues = partyValues(
        'resilienza',
        leggiNumero(resilienzaController),
      );
      final volValues = partyValues('volonta', leggiNumero(volontaController));
      final matValues = partyValues('materia', leggiNumero(materiaController));
      final ocuValues = partyValues('oculum', leggiNumero(oculumController));

      final partyResilienza = average(resValues);
      final partyOculum = average(ocuValues);
      final volMin = volValues.reduce((a, b) => min(a, b));
      final volMax = volValues.reduce((a, b) => max(a, b));
      final volAvg = average(volValues);
      final volSpread = max(0, volMax - volMin);
      final matMin = matValues.reduce((a, b) => min(a, b));
      final matMax = matValues.reduce((a, b) => max(a, b));
      final matAvg = average(matValues);
      final matSpread = max(0, matMax - matMin);

      final participantLow = countedMembers;
      final participantHigh = countedMembers * 5;
      final resRoll = rollBetween(
        partyResilienza + participantLow,
        partyResilienza + participantHigh,
      );
      final ocuRoll = rollBetween(
        partyOculum + participantLow,
        partyOculum + participantHigh,
      );
      final volRoll = rollBetween(
        volSpread == 0 ? volAvg - 3 : volMin - 2,
        volSpread == 0 ? volAvg + 5 : volMax + max(3, volSpread ~/ 2),
      );
      final matRoll = rollBetween(
        matSpread >= 5 ? matAvg : matAvg - 4,
        matSpread >= 5 ? matMax : matAvg + 5,
      );

      final difficultyMultiplier = switch (diff) {
        'oculum' => 1.24,
        'difficile' => 1.13,
        'facile' => 0.90,
        _ => 1.0,
      };
      final bossBonus = lowerType.contains('boss')
          ? (lowerType.contains('mini') ? 2 + grade * 2 : 5 + grade * 4)
          : 0;
      final levelBonus = max(0, level - 2) ~/ 2 + max(0, grade) * 2;

      int tuneEnemyStat(int value, {bool bossFavored = false}) {
        final tuned =
            (value * difficultyMultiplier).round() +
            levelBonus +
            (bossFavored ? bossBonus : bossBonus ~/ 2);
        return max(1, tuned);
      }

      result['resilienza'] = tuneEnemyStat(resRoll, bossFavored: true);
      result['volonta'] = tuneEnemyStat(volRoll);
      result['materia'] = tuneEnemyStat(matRoll);
      result['oculum'] = tuneEnemyStat(ocuRoll, bossFavored: true);
      final normalizedDescription = oculumNormalizeText(description);
      if (normalizedDescription.contains('patalpa')) {
        result['resilienza'] = max(result['resilienza'] ?? 0, 15);
        result['volonta'] = max(result['volonta'] ?? 0, 3);
        result['materia'] = max(result['materia'] ?? 0, 15);
        result['oculum'] = max(result['oculum'] ?? 0, 10);
      }
      if (isFolliaGhostText(normalizedDescription)) {
        result['resilienza'] = ((result['resilienza'] ?? 0) * 1.22).round();
        result['volonta'] = ((result['volonta'] ?? 0) * 1.20).round();
        result['materia'] = max(1, ((result['materia'] ?? 0) * 1.12).round());
        result['oculum'] = ((result['oculum'] ?? 0) * 1.28).round();
        if (normalizedDescription.contains('tre donne')) {
          result['resilienza'] = ((result['resilienza'] ?? 0) * 1.35).round();
          result['materia'] = ((result['materia'] ?? 0) * 1.18).round();
        }
      }
    }
    result['countedMembers'] = countedMembers;
    result['participantExtra'] = forceEnemyProfile || isEnemyTypeName(tipo)
        ? countedMembers
        : 0;
    result['profile'] = mode == 'strongest'
        ? 2
        : mode == 'weakest'
        ? -1
        : 0;
    return result;
  }

  bool isEnemyTypeName(String tipo) {
    final lower = tipo.toLowerCase();
    return lower.contains('mostro') ||
        lower.contains('boss') ||
        lower.contains('nemic');
  }

  /// Piccoli tratti con cui una creatura generata si distingue senza alterare
  /// le sue statistiche base. I bonus ai sottotratti usano la stessa sintassi
  /// del parser delle schede e quindi entrano davvero nel tiro corrispondente.
  /// Il +5 e' deliberatamente riservato ai soli sottotratti.
  List<String> generatedMonsterRoleTraits({
    required String description,
    required String name,
    required int profile,
    bool monsterBookSpawn = false,
  }) {
    final text = oculumNormalizeText('$name $description');
    final rng = Random();
    // Un profilo forte ha sempre una particolarita'; negli altri casi resta
    // una scoperta occasionale. Il Bestiario e' l'eccezione esplicita: le
    // sue creature ricevono sempre cinque lanci mirati sui sottotratti.
    if (!monsterBookSpawn && profile <= 0 && rng.nextInt(100) >= 18) {
      return const <String>[];
    }

    final arcane =
        text.contains('oculum') ||
        text.contains('mag') ||
        text.contains('raggio') ||
        text.contains('elemental');
    final ice = text.contains('ghiaccio') || text.contains('glacial');
    final stealth =
        text.contains('ombra') ||
        text.contains('assassin') ||
        text.contains('ragno') ||
        text.contains('bandit');
    final brute =
        text.contains('orco') ||
        text.contains('ogre') ||
        text.contains('gigante') ||
        text.contains('minotauro') ||
        text.contains('troll') ||
        text.contains('demone');
    final guardian =
        text.contains('golem') ||
        text.contains('protett') ||
        text.contains('corazz') ||
        text.contains('pietra') ||
        text.contains('pinepine');
    final undead =
        text.contains('scheletr') ||
        text.contains('zombi') ||
        text.contains('lich') ||
        text.contains('vampir') ||
        text.contains('immortale');

    final subtraits = arcane
        ? const ['Manifestazione del Potere', 'Canalizzazione', 'Occultismo']
        : ice
        ? const ['Resistenza', 'Riflessi', 'Sopravvivenza']
        : stealth
        ? const ['Velo', 'Precisione', 'Percezione']
        : brute
        ? const ['Forza', 'Pressione', 'Resistenza']
        : guardian
        ? const ['Resistenza', 'Fermezza', 'Strategia']
        : undead
        ? const ['Fermezza', 'Crepa', 'Concentrazione']
        : const ['Percezione', 'Riflessi', 'Adattamento'];
    final subtraitTotals = <String, int>{};
    final subtraitRolls = monsterBookSpawn ? 5 : 1;
    for (var roll = 0; roll < subtraitRolls; roll++) {
      final subtrait = subtraits[rng.nextInt(subtraits.length)];
      // Il +1..+6 appartiene al singolo lancio del Bestiario. Le ripetizioni
      // si sommano sullo stesso sottotratto: meno affinità, più peso su
      // ciascuna di esse, senza inventare capacità non pertinenti.
      final amount = monsterBookSpawn ? 1 + rng.nextInt(6) : 1 + rng.nextInt(5);
      subtraitTotals.update(
        subtrait,
        (value) => value + amount,
        ifAbsent: () => amount,
      );
    }
    final effectRoll = rng.nextInt(4);
    final effect = switch (effectRoll) {
      0 => '@VC+${1 + rng.nextInt(3)}',
      1 => '@CM+${1 + rng.nextInt(3)}',
      // Reazione e Reazione veloce sono azioni bonus reali della scheda.
      2 => rng.nextBool() ? '@Reazione+1' : '@ReazioneVeloce+1',
      _ =>
        ice
            ? '@effetto:Resistenze(1d3)'
            : guardian
            ? '@effetto:Tenacia(1d3)'
            : undead
            ? '@effetto:Rigenerazione(1d3)'
            : '@effetto:Adrenalina(1d3)',
    };
    final traits = <String>[
      for (final entry in subtraitTotals.entries)
        '@${entry.key}+${entry.value}',
    ];
    // Oltre ai cinque lanci garantiti del Bestiario, condizioni e bonus di
    // combattimento restano una variazione rara e indipendente.
    if (profile > 0 || rng.nextInt(100) < 18) traits.add(effect);
    return traits;
  }

  int quickPartyAverageValue(String key, {int fallback = 0}) {
    final party = partyStatsCountIndexes();
    final source = party.isEmpty ? <int>[schedaCorrente] : party;
    if (source.isEmpty) return fallback;
    final total = source.fold<int>(
      0,
      (sum, index) => sum + max(0, sheetIntValueAt(index, key)),
    );
    return max(0, (total / source.length).round());
  }

  int suggestedQuickSheetLevel(bool enemyProfile) {
    final written = max(0, leggiNumero(quickSheetLevelController));
    if (written > 0) return written;
    final base = quickPartyAverageValue(
      'livello',
      fallback: leggiNumero(livelloController),
    );
    final diffBonus = switch (normalizedCampaignDifficulty()) {
      'oculum' => 5,
      'difficile' => 3,
      'facile' => 1,
      _ => 2,
    };
    return max(1, base + diffBonus + (enemyProfile ? 1 : 0));
  }

  int quickMonsterStatBudget(String tipo, int livello, int grado) {
    if (!tipo.toLowerCase().contains('mostro')) return 0;
    return oculumGeneratedMonsterBudget(tipo, livello);
  }

  Map<String, int> randomQuickMonsterStats(
    int points, {
    String hint = '',
    bool hasSkills = true,
    bool hasOculumArt = false,
  }) => oculumDistributeMonsterStats(
    points,
    hasSkills: hasSkills,
    hasOculumArt: hasOculumArt,
    role: hint,
  );

  List<
    ({
      String id,
      String label,
      String name,
      String type,
      String side,
      String description,
      String artMode,
      bool enemy,
    })
  >
  folliaGeneratorPresets() => [
    const (
      id: 'infant_worm_head',
      label: 'Testa errata',
      name: 'Testa di infante errata',
      type: 'Mostro Mini Boss',
      side: 'enemy',
      artMode: 'illness',
      enemy: true,
      description:
          'Mostro fantasma errato da Follia: testa di infante ripiena di vermi. Fluttua trasparente guardando il vuoto con occhi completamente bianco latte. I vermi la mangiano, ma la carne trasparente si rigenera sempre. Ha Pensiero pesante, Apertura Mentale e infezione entro 9 ore se la Open skill riesce.',
    ),
    const (
      id: 'three_women',
      label: 'Le Tre Donne',
      name: 'Le Tre Donne',
      type: 'Mostro Boss',
      side: 'enemy',
      artMode: 'illness',
      enemy: true,
      description:
          'Mostro fantasma errato da Follia: due donne attaccate da una terza, due braccia, due gambe e tre teste, una al centro del petto e due sui colli a destra e sinistra. Riflette la luce nella sua trasparenza. Tank con tre vite: modifica il suolo con spuntoni, buchi e muro difensivo.',
    ),
    (
      id: 'coro_facce_spezzate',
      label: systemMonsterPresetLabel(_brokenFacesDisplayName),
      name: _brokenFacesDisplayName,
      type: 'Mostro',
      side: 'enemy',
      artMode: 'illness',
      enemy: true,
      description:
          'Mostro Follia fantasma: maschere incrinate fuse in un coro nero. Urlo della Memoria stunna, Eco Follia aumenta la follia presa, Frantuma Volonta crea Vero Svantaggio.',
    ),
    const (
      id: 'utero_di_specchio',
      label: 'Utero Specchio',
      name: 'Utero di Specchio',
      type: 'Mostro Mini Boss',
      side: 'enemy',
      artMode: 'illness',
      enemy: true,
      description:
          'Mini Boss Follia: guscio riflettente con occhi interni. Copia paure, riflette skill con critico e chiude il bersaglio in immagini false.',
    ),
    const (
      id: 'giullare_ossa_filo',
      label: 'Giullare Filo',
      name: 'Giullare Ossa-Filo',
      type: 'Mostro',
      side: 'enemy',
      artMode: 'illness',
      enemy: true,
      description:
          'Mostro Follia veloce: burattino d ossa appeso a fili neri. La risata stunna, i fili tagliano reazioni e lo scatto appeso da vantaggio.',
    ),
    const (
      id: 'santo_vene_candela',
      label: 'Santo Candela',
      name: 'Santo delle Vene di Candela',
      type: 'Mostro Boss',
      side: 'enemy',
      artMode: 'illness',
      enemy: true,
      description:
          'Boss Follia: santo di cera, aghi e vene accese. Brucia certezze, rigenera il proprio orrore e marchia il Fato.',
    ),
  ];

  String get _brokenFacesDisplayName =>
      monsterBookEntryById('coro_facce_spezzate')?.nameIt ??
      'Coro delle Facce Spezzate';

  bool _isBrokenFacesText(String normalized) =>
      normalized.contains('facce spezzate') ||
      normalized.contains('broken faces') ||
      (normalized.isNotEmpty &&
          normalized == oculumNormalizeText(_brokenFacesDisplayName));

  bool isFolliaGhostText(String raw) {
    final text = oculumNormalizeText(raw);
    return text.contains('follia') ||
        text.contains('illness') ||
        text.contains('errat') ||
        text.contains('incubo') ||
        text.contains('trasparent') ||
        text.contains('infante') ||
        text.contains('vermi') ||
        text.contains('tre donne') ||
        _isBrokenFacesText(text) ||
        text.contains('utero di specchio') ||
        text.contains('ossa-filo') ||
        text.contains('vene di candela');
  }

  ({String description, String name, String type, String artMode})?
  folliaPresetById(String id) {
    for (final preset in folliaGeneratorPresets()) {
      if (preset.id == id) {
        return (
          description: preset.description,
          name: preset.name,
          type: preset.type,
          artMode: preset.artMode,
        );
      }
    }
    return null;
  }

  Future<void> creaSchedaRapidaFollia(String presetId) async {
    final preset = folliaPresetById(presetId);
    if (preset == null) return;

    if (!haPermessiMaster && !folliaGeneratoreSbloccato()) {
      setState(() {
        risultato = t(
          'Generatore Follia bloccato: serve almeno 1 Follia nel party.',
          'Madness generator locked: the party needs at least 1 Madness.',
        );
        aggiungiLog(risultato);
      });
      return;
    }

    quickSheetNameController.text = preset.name;
    quickSheetDescriptionController.text = preset.description;
    quickSheetCountController.text = '1';
    quickSheetArtMode = preset.artMode;
    await creaSchedaRapidaMaster(
      forcedType: preset.type,
      fallbackName: preset.name,
      sideOverride: 'enemy',
      forceEnemyProfile: true,
    );
  }

  void restoreMonsterBookCustomization(Map<String, dynamic> json) {
    final restoredEntries = <MonsterBookEntry>[];
    final entriesRaw = json['monsterBookCustomEntries'];
    if (entriesRaw is List) {
      for (final raw in entriesRaw.whereType<Map>()) {
        try {
          final entry = MonsterBookEntry.fromJson(
            Map<String, dynamic>.from(raw),
          );
          if (entry.id.isNotEmpty && entry.nameIt.isNotEmpty) {
            restoredEntries.add(entry);
          }
        } catch (error) {
          debugPrint('Monster Book entry ignored: $error');
        }
      }
    }

    final restoredRemoved = <String>{};
    final removedRaw = json['monsterBookRemovedIds'];
    if (removedRaw is List) {
      restoredRemoved.addAll(
        removedRaw
            .map((value) => '$value'.trim())
            .where((value) => value.isNotEmpty),
      );
    }

    monsterBookCustomEntries
      ..clear()
      ..addAll(restoredEntries);
    monsterBookRemovedIds
      ..clear()
      ..addAll(restoredRemoved);
    _configureCampaignMonsterBook();
  }

  void _configureCampaignMonsterBook() {
    configureMonsterBookEntries(
      customEntries: monsterBookCustomEntries,
      removedIds: monsterBookRemovedIds,
    );
  }

  bool receiveRealtimeMonsterBookSnapshot(Map<String, dynamic> payload) {
    if (realtimeIsMasterRole ||
        !readBoolValue(payload['fromMaster']) ||
        '${payload['campaignId'] ?? ''}'.trim() != activeCampaignId) {
      return false;
    }
    final entriesRaw = payload['entries'];
    final byId = <String, MonsterBookEntry>{};
    if (entriesRaw is List) {
      for (final raw in entriesRaw.whereType<Map>()) {
        try {
          final entry = MonsterBookEntry.fromJson(
            Map<String, dynamic>.from(raw),
          );
          if (entry.id.trim().isNotEmpty && entry.nameIt.trim().isNotEmpty) {
            byId[entry.id.trim()] = entry;
          }
        } catch (_) {
          // Un record corrotto non invalida l'intero aggiornamento del Master.
        }
      }
    }
    final removed = <String>{
      if (payload['removedIds'] is List)
        for (final raw in payload['removedIds'] as List)
          if ('$raw'.trim().isNotEmpty) '$raw'.trim(),
    };
    monsterBookCustomEntries
      ..clear()
      ..addAll(byId.values);
    monsterBookRemovedIds
      ..clear()
      ..addAll(removed);
    _configureCampaignMonsterBook();
    aggiungiLog(
      t(
        'Monster Book aggiornato dal Master.',
        'Monster Book updated by the Master.',
      ),
    );
    return true;
  }

  String newMonsterBookEntryId(String name) {
    final base = oculumNormalizeText(
      name,
    ).replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
    final prefix = base.isEmpty
        ? 'custom_entry'
        : oculumIsRetiredMonsterId(base)
        ? 'custom_$base'
        : base;
    var id = prefix;
    var suffix = 2;
    final used = <String>{
      for (final entry in defaultMonsterBookEntries) entry.id,
      for (final entry in monsterBookCustomEntries) entry.id,
    };
    while (used.contains(id)) {
      id = '${prefix}_$suffix';
      suffix++;
    }
    return id;
  }

  Future<void> upsertMonsterBookEntry(MonsterBookEntry entry) async {
    final index = monsterBookCustomEntries.indexWhere(
      (existing) => existing.id == entry.id,
    );
    setState(() {
      if (index >= 0) {
        monsterBookCustomEntries[index] = entry;
      } else {
        monsterBookCustomEntries.add(entry);
      }
      monsterBookRemovedIds.remove(entry.id);
      _configureCampaignMonsterBook();
      risultato = t(
        'Preset Monster Book salvato: ${entry.nameIt}.',
        'Monster Book preset saved: ${entry.nameEn}.',
      );
      aggiungiLog(risultato);
    });
    await salvaDati();
    if (realtimeIsMasterRole) {
      sendRealtimeMasterVisiblePartyTokens();
      sendRealtimeMonsterBookSnapshot();
    }
  }

  Future<void> removeMonsterBookEntry(MonsterBookEntry entry) async {
    setState(() {
      monsterBookCustomEntries.removeWhere((custom) => custom.id == entry.id);
      monsterBookRemovedIds.add(entry.id);
      _configureCampaignMonsterBook();
      risultato = t(
        'Preset rimosso dal Monster Book: ${entry.nameIt}.',
        'Preset removed from the Monster Book: ${entry.nameEn}.',
      );
      aggiungiLog(risultato);
    });
    await salvaDati();
    if (realtimeIsMasterRole) sendRealtimeMonsterBookSnapshot();
  }

  Future<void> resetMonsterBookCustomization() async {
    setState(() {
      monsterBookCustomEntries.clear();
      monsterBookRemovedIds.clear();
      _configureCampaignMonsterBook();
      risultato = t(
        'Monster Book ripristinato ai preset originali.',
        'Monster Book restored to the original presets.',
      );
      aggiungiLog(risultato);
    });
    await salvaDati();
    if (realtimeIsMasterRole) sendRealtimeMonsterBookSnapshot();
  }

  List<
    ({
      String id,
      String label,
      String name,
      String type,
      String side,
      String description,
      String artMode,
      bool enemy,
    })
  >
  systemMonsterGeneratorPresets() => [
    for (final monster in monsterBookEntries)
      (
        id: monster.id,
        label: systemMonsterPresetLabel(monster.nameIt),
        name: monster.nameIt,
        type: monster.presetType,
        side: monster.generationSide,
        artMode: systemMonsterPresetArtMode(monster),
        enemy: monster.generationSide == 'enemy',
        description: systemMonsterGeneratorDescription(monster),
      ),
  ];

  bool systemMonsterPresetIsVariantId(String id) =>
      RegExp(r'_variante_[a-z]+$').hasMatch(id);

  String systemMonsterPresetBaseId(String id) =>
      id.replaceFirst(RegExp(r'_variante_[a-z]+$'), '');

  List<MonsterBookEntry> systemMonsterPresetForms(String id) {
    final baseId = systemMonsterPresetBaseId(id.trim());
    final base = monsterBookEntryById(baseId);
    if (base == null || oculumIsRetiredMonsterId(base.id)) {
      return const <MonsterBookEntry>[];
    }
    return <MonsterBookEntry>[
      base,
      ...monsterBookEntries.where(
        (entry) => entry.id.startsWith('${base.id}_variante_'),
      ),
    ];
  }

  String resolveSystemMonsterPresetId(
    String baseId, {
    String requestedVariantId = '',
  }) {
    if (oculumIsRetiredMonsterId(baseId)) return baseId;
    final forms = systemMonsterPresetForms(baseId);
    if (forms.isEmpty) return baseId;
    if (requestedVariantId.isNotEmpty &&
        forms.any((entry) => entry.id == requestedVariantId)) {
      return requestedVariantId;
    }
    return forms[Random().nextInt(forms.length)].id;
  }

  String systemMonsterGeneratorDescription(MonsterBookEntry monster) {
    final weaponLine = monster.canWieldWeapons
        ? 'Armi: puo impugnare ${monster.weaponTags.join(', ')}. Armature: ${monster.armorTags.isEmpty ? 'nessuna preferenza' : monster.armorTags.join(', ')}.'
        : 'Armi: non impugna armi, usa corpo, forma o poteri naturali.';
    return [
      'Aspetto e comportamento: ${oculumMonsterOverview(monster)}',
      'Elemento: ${elementDisplayName(monster.elementId)}.',
      weaponLine,
      'Abilità: ${monster.skillIds.map((id) => monsterBookSkillText(id).split('—').first.trim()).join(', ')}. Ogni tecnica è consultabile separatamente nella scheda.',
      'Drop: ${monster.dropIds.map(oculumMonsterDropName).join(', ')}.',
      'Ritratto, statistiche, abilità, drop, Vita e note restano modificabili dopo la creazione.',
    ].join('\n');
  }

  String systemMonsterReadableId(String id) {
    final clean = id
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (clean.isEmpty) return id;
    return clean[0].toUpperCase() + clean.substring(1);
  }

  String systemMonsterPresetLabel(String name) {
    final clean = cleanUiText(name).trim();
    if (clean.length <= 18) return clean;
    return '${clean.substring(0, 17)}...';
  }

  String systemMonsterPresetType(MonsterBookEntry monster) {
    return monster.presetType;
  }

  String systemMonsterPresetArtMode(MonsterBookEntry monster) {
    final element = oculumNormalizeElementId(monster.elementId);
    final text = oculumNormalizeText(
      '${monster.speciesNameIt} ${monster.speciesNameEn} ${monster.descIt} ${monster.descEn} $element',
    );
    if (monster.isNullFateless ||
        element == 'vuoto' ||
        element == 'nullum' ||
        text.contains('null') ||
        text.contains('oblit')) {
      return 'null';
    }
    if (text.contains('zombie') ||
        text.contains('grimorio') ||
        text.contains('contrasto')) {
      return 'grimorio';
    }
    if (text.contains('follia') || text.contains('errat')) return 'illness';
    if (element == 'fisico' ||
        element == 'metallo' ||
        element == 'osso' ||
        element == 'cenere' ||
        element == 'natura' ||
        element == 'bestiale' ||
        text.contains('cavaliere') ||
        text.contains('fabbro')) {
      return 'martial';
    }
    if (text.contains('slime') || text.contains('patalpa')) return 'none';
    return 'oculum';
  }

  ({
    String description,
    String name,
    String type,
    String artMode,
    String side,
    bool enemy,
  })?
  systemMonsterPresetById(String id) {
    for (final preset in systemMonsterGeneratorPresets()) {
      if (preset.id == id) {
        return (
          description: preset.description,
          name: preset.name,
          type: preset.type,
          artMode: preset.artMode,
          side: preset.side,
          enemy: preset.enemy,
        );
      }
    }
    return null;
  }

  Future<void> creaSchedaRapidaMostroSistema(
    String presetId, {
    String requestedVariantId = '',
  }) async {
    final resolvedPresetId = resolveSystemMonsterPresetId(
      presetId,
      requestedVariantId: requestedVariantId,
    );
    final preset = systemMonsterPresetById(resolvedPresetId);
    final source = monsterBookEntryById(resolvedPresetId);
    if (preset == null) return;
    quickSheetNameController.text = preset.name;
    quickSheetDescriptionController.text = preset.description;
    quickSheetCountController.text = '1';
    quickSheetArtMode = preset.artMode;
    await creaSchedaRapidaMaster(
      forcedType: preset.type,
      fallbackName: preset.name,
      sideOverride: preset.side,
      forceEnemyProfile: preset.enemy,
      monsterBookSource: source,
    );
  }

  List<String> partyResistanceFragilityElements() {
    final found = <String>[];

    void add(String raw) {
      final id = oculumNormalizeElementId(raw);
      if (id.isEmpty || id == 'sconosciuto' || found.contains(id)) return;
      found.add(id);
    }

    final candidates = <String>[
      ...oculumDefaultElementIds,
      ...customDamageTypes,
      for (final monster in monsterBookEntries) monster.elementId,
    ];
    final indexes = partyStatsCountIndexes();
    final source = indexes.isEmpty ? <int>[schedaCorrente] : indexes;
    for (final index in source) {
      if (index < 0 || index >= schedePersonaggio.length) continue;
      final sheet = schedePersonaggio[index];
      final text = oculumNormalizeText(
        '${sheet['buffMalusRapidi'] ?? ''} ${sheet['notePersonaggio'] ?? ''} '
        '${sheet['background'] ?? ''} ${sheet['customDamageTypes'] ?? ''}',
      );
      if (!text.contains('resistenza') &&
          !text.contains('resistent') &&
          !text.contains('fragil') &&
          !text.contains('vulnerabil')) {
        continue;
      }
      for (final candidate in candidates) {
        final id = oculumNormalizeElementId(candidate);
        final label = oculumNormalizeText(elementDisplayName(candidate));
        if (text.contains(id) || (label.isNotEmpty && text.contains(label))) {
          add(candidate);
        }
      }
    }
    return found;
  }

  List<String> generatedEntityElements(String description, String name) {
    final text = oculumNormalizeText('$description $name');
    final found = <String>[];

    void add(String id) {
      final normalized = oculumNormalizeElementId(id);
      if (normalized.isNotEmpty && !found.contains(normalized)) {
        found.add(normalized);
      }
    }

    for (final monster in monsterBookEntries) {
      if (_monsterIdentityMatches(monster, text)) {
        add(monster.elementId);
      }
    }

    final affinity = partyResistanceFragilityElements();
    if (affinity.isNotEmpty && Random().nextInt(100) < 55) {
      add(affinity[Random().nextInt(affinity.length)]);
    }

    if (text.contains('fuoco') ||
        text.contains('fiamma') ||
        text.contains('brucia')) {
      add('fuoco');
    }
    if (text.contains('ghiaccio') ||
        text.contains('gelo') ||
        text.contains('fredd')) {
      add('gelo');
    }
    if (text.contains('fulmine') || text.contains('elettr')) {
      add('fulmine');
    }
    if (text.contains('sangue') ||
        text.contains('pelle') ||
        text.contains('muscol')) {
      add('sangue');
    }
    if (text.contains('zombie') ||
        text.contains('decaden') ||
        text.contains('morto')) {
      add('necrotico');
    }
    if (text.contains('palude') ||
        text.contains('opale') ||
        text.contains('cobalto')) {
      add('acqua');
      add('palude');
    }
    if (text.contains('opale') || text.contains('cristall')) {
      add('cristallo');
    }
    if (text.contains('sole') ||
        text.contains('solar') ||
        text.contains('oro')) {
      add('solare');
    }
    if (text.contains('campana') || text.contains('ruggine')) {
      add('ruggine');
    }
    if (text.contains('specchio')) {
      add('specchio');
    }
    if (text.contains('filo') || text.contains('burattino')) {
      add('filo');
    }
    if (text.contains('candela') || text.contains('cera')) {
      add('cera');
    }
    if (text.contains('ombra') || text.contains('invisibil')) {
      add('oscuro');
    }
    if (text.contains('suono') ||
        text.contains('urlo') ||
        text.contains('strill')) {
      add('sonoro');
    }
    if (text.contains('slime') || text.contains('gelatina')) {
      add('slime');
    }
    if (text.contains('foresta') ||
        text.contains('radice') ||
        text.contains('patalpa')) {
      add('natura');
    }
    if (text.contains('null') ||
        text.contains('oblit') ||
        text.contains('vuoto')) {
      add('vuoto');
    }
    if (isFolliaGhostText(text) ||
        text.contains('pensier') ||
        text.contains('cervello')) {
      add('psichico');
      add('necrotico');
    }
    if (text.contains('contrasto') || text.contains('forze contrastanti')) {
      add('sacro');
      add('diabolico');
    }
    if (found.isEmpty) {
      add(isEnemyTypeName(quickSheetType) ? 'fisico' : 'magia');
    }
    return found.take(4).toList();
  }

  String generatedEntityKind(String description, String name, String tipo) {
    final text = oculumNormalizeText('$description $name');
    if (text.contains('tre donne')) return 'Errato - Le Tre Donne';
    if (_isBrokenFacesText(text) ||
        _isBrokenFacesText(oculumNormalizeText(name))) {
      return _brokenFacesDisplayName;
    }
    if (text.contains('utero di specchio')) return 'Utero di Specchio';
    if (text.contains('ossa-filo') || text.contains('giullare')) {
      return 'Giullare Ossa-Filo';
    }
    if (text.contains('vene di candela') || text.contains('santo')) {
      return 'Santo delle Vene di Candela';
    }
    if (text.contains('infante') || text.contains('vermi')) {
      return 'Errato - Testa di infante';
    }
    if (isFolliaGhostText(text)) return 'Errato di Follia';
    for (final monster in monsterBookEntries) {
      if (_monsterIdentityMatches(monster, text)) {
        return monster.nameIt;
      }
    }
    if (text.contains('patalpa')) return 'Patalpa Dolce';
    if (text.contains('zombie') && text.contains('mago')) {
      return 'Mago zombie in decadenza';
    }
    if (text.contains('opale') || text.contains('palude')) return 'Opalus';
    if (text.contains('sole') || text.contains('ali') || text.contains('oro')) {
      return 'Ushrin';
    }
    if (text.contains('campana') || text.contains('ruggine')) {
      return 'Cavaliere Campana Ruggine';
    }
    if (text.contains('foresta')) return 'Forest Demon';
    if (text.contains('slime')) return 'Kitty Slime';
    return tipo.contains('Boss') ? 'Orrore superiore' : 'Mostro generato';
  }

  String generatedArtModeForDescription(String description) {
    final text = oculumNormalizeText(description);
    if (isFolliaGhostText(text)) {
      return quickSheetArtMode == 'random' ? 'illness' : quickSheetArtMode;
    }
    if (text.contains('grimorio') ||
        (text.contains('zombie') && text.contains('mago')) ||
        text.contains('forze contrastanti')) {
      return 'grimorio';
    }
    if (text.contains('oblit') || text.contains('null')) return 'null';
    if (quickSheetArtMode != 'random') return quickSheetArtMode;
    final roll = Random().nextInt(100);
    if (roll < 44) return 'martial';
    if (roll < 80) return 'oculum';
    if (roll < 87) return 'emblem';
    if (roll < 92) return 'defiled';
    if (roll < 97) return 'grimorio';
    if (roll < 99) return 'null';
    return 'none';
  }

  CharacterSkill generatedEntitySkill({
    required String name,
    required String element,
    required int level,
    required int grade,
    required int index,
    bool defensive = false,
  }) {
    final label = elementDisplayName(element);
    final power = oculumMonsterScaledPower(
      level: level,
      miniBoss: grade >= 2,
      boss: grade >= 3,
      slot: index,
    );
    final cooldown = defensive ? 4 + index : 2 + index;
    final cost = defensive
        ? '${max(1, 2 + grade)} Materia'
        : '${max(1, 2 + grade)} Oculum';
    final verb = defensive ? 'Scudo' : 'Morso';
    return CharacterSkill(
      nome: '$verb $label $index',
      tipo: defensive ? 'Difesa mostro' : 'Skill mostro',
      costo: cost,
      cooldown: '$cooldown turni',
      descrizione: defensive
          ? 'Raccoglie le forze e si chiude in una difesa $label. @Difesa+$power $element'
          : 'Un colpo $label nato dal corpo. @Danni+$power $element${element.toLowerCase() == 'shadow' ? '. L ombra cresce insieme al ritmo dello scontro, senza superare il suo limite naturale.' : ''}',
      danni: defensive ? 0 : power,
      difesa: defensive ? power : 0,
      equipaggiata: true,
      forme: [
        CharacterSkillForm(
          nome: 'Forma I',
          tipo: defensive ? 'Difesa' : 'Attacco',
          livello: 'I',
          costo: cost,
          cooldown: '$cooldown turni',
          descrizione: defensive
              ? 'Riduce il prossimo impatto. @Difesa+$power $element'
              : 'Attacco base $label. @Danni+$power $element',
        ),
        CharacterSkillForm(
          nome: 'Forma II',
          tipo: defensive ? 'Difesa' : 'Attacco',
          livello: 'II',
          costo: '${max(2, 3 + grade)} Oculum',
          cooldown: '${cooldown + 1} turni',
          descrizione: defensive
              ? 'La difesa diventa piu dura. @Difesa+${power + level} $element'
              : 'La ferita porta pressione. @Danni+${power + level} $element',
        ),
        CharacterSkillForm(
          nome: 'Forma III',
          tipo: defensive ? 'Difesa' : 'Attacco',
          livello: 'III',
          costo: '${max(4, 5 + grade * 2)} Oculum',
          cooldown: '${cooldown + 2} turni',
          descrizione: defensive
              ? 'Assorbe e prepara risposta. @Difesa+${power + level + grade * 6} $element'
              : 'Colpo pieno con effetto secondario. @Danni+${power + level + grade * 6} $element',
        ),
      ],
    );
  }

  List<CharacterSkill> generatedFolliaMonsterSkills({
    required String kind,
    required int level,
    required int grade,
  }) {
    final power = max(10, level + grade * 6);
    final quest = 'Quest skill: livello $level del mostro.';
    final normalizedKind = oculumNormalizeText(kind);
    if (_isBrokenFacesText(normalizedKind)) {
      return [
        CharacterSkill(
          nome: 'Urlo della Memoria',
          tipo: 'Skill mostro Follia',
          costo: '2 Oculum',
          cooldown: '3 turni',
          descrizione:
              'Il coro urla con tutte le maschere: @Danni+${power + 10} Psichico e Stun se il bersaglio fallisce Volonta.\n$quest',
          danni: power + 10,
          equipaggiata: true,
        ),
        CharacterSkill(
          nome: 'Eco Follia',
          tipo: 'Skill mostro Follia',
          costo: '1 reazione',
          cooldown: '4 turni',
          descrizione:
              'Quando qualcuno usa Oculum vicino al coro, rimbalza un eco. Aggiunge 1 Follia e @Danni+${power ~/ 2} Sonoro.',
          danni: power ~/ 2,
          equipaggiata: true,
        ),
        CharacterSkill(
          nome: 'Frantuma Volonta',
          tipo: 'Skill mostro Follia',
          costo: '3 Oculum',
          cooldown: '5 turni',
          descrizione:
              'Una faccia si rompe e guarda il bersaglio: Vero Svantaggio al prossimo tiro e @Danni+${power + grade * 6} Necrotico.',
          danni: power + grade * 6,
          equipaggiata: true,
        ),
      ];
    }
    if (normalizedKind.contains('utero di specchio')) {
      return [
        CharacterSkill(
          nome: 'Nascita Riflessa',
          tipo: 'Skill mostro Follia',
          costo: '4 Oculum',
          cooldown: '4 turni',
          descrizione:
              'Copia la paura piu forte vista nel round. @Danni+${power + 14} Specchio e se critta riflette una skill appena subita.',
          danni: power + 14,
          equipaggiata: true,
        ),
        CharacterSkill(
          nome: 'Guscio d Argento',
          tipo: 'Skill mostro Follia',
          costo: '2 Materia',
          cooldown: '3 turni',
          descrizione:
              'Chiude il guscio e mostra occhi interni. @Difesa+${power + 16} Specchio, resistenza fisica per un turno.',
          difesa: power + 16,
          equipaggiata: true,
        ),
        CharacterSkill(
          nome: 'Falsa Gestazione',
          tipo: 'Skill mostro Follia',
          costo: '5 Oculum',
          cooldown: '6 turni',
          descrizione:
              'Intrappola il bersaglio in immagini false: Stun 1 se fallisce, o Vero Svantaggio se pareggia.',
          equipaggiata: true,
        ),
      ];
    }
    if (normalizedKind.contains('ossa-filo') ||
        normalizedKind.contains('giullare')) {
      return [
        CharacterSkill(
          nome: 'Risata Appesa',
          tipo: 'Skill mostro Follia',
          costo: '1 Oculum',
          cooldown: '2 turni',
          descrizione:
              'Ride tirato dai fili: @Danni+${power + 6} Sonoro e Stun se il tiro del bersaglio e 6 o meno.',
          danni: power + 6,
          equipaggiata: true,
        ),
        CharacterSkill(
          nome: 'Taglia Reazione',
          tipo: 'Skill mostro Follia',
          costo: '1 azione',
          cooldown: '3 turni',
          descrizione:
              'I fili neri tagliano lo spazio: il bersaglio perde una reazione o prende @Danni+${power + 4} Filo.',
          danni: power + 4,
          equipaggiata: true,
        ),
        CharacterSkill(
          nome: 'Scatto Burattino',
          tipo: 'Skill mostro Follia',
          costo: '2 Materia',
          cooldown: '2 turni',
          descrizione:
              'Si tira su un filo e diventa quasi invisibile per una azione, ottenendo vantaggio al prossimo colpo.',
          equipaggiata: true,
        ),
      ];
    }
    if (normalizedKind.contains('vene di candela') ||
        normalizedKind.contains('santo')) {
      return [
        CharacterSkill(
          nome: 'Aureola di Aghi',
          tipo: 'Skill mostro Follia',
          costo: '6 Oculum',
          cooldown: '4 turni',
          descrizione:
              'Gli aghi dell aureola cadono come pioggia: @Danni+${power + 28} Cera e Fragilita se fallisci.',
          danni: power + 28,
          equipaggiata: true,
        ),
        CharacterSkill(
          nome: 'Benedizione delle Vene',
          tipo: 'Skill mostro Follia',
          costo: '5 Oculum',
          cooldown: '5 turni',
          descrizione:
              'Rigenera orrore: cura 25% HP, ottiene @Difesa+${power + 20} Sangue e brucia chi lo colpisce.',
          difesa: power + 20,
          equipaggiata: true,
        ),
        CharacterSkill(
          nome: 'Marchio del Fato Cotto',
          tipo: 'Skill mostro Follia',
          costo: '8 Oculum',
          cooldown: '7 turni',
          descrizione:
              'Marchia il Fato del bersaglio: Vero Svantaggio e @Danni+${power + 36} Psichico. Con critico impedisce una cura.',
          danni: power + 36,
          equipaggiata: true,
        ),
      ];
    }
    if (normalizedKind.contains('tre donne')) {
      return [
        CharacterSkill(
          nome: 'Spuntoni',
          tipo: 'Skill mostro Follia',
          costo: '1 azione',
          cooldown: '2 turni',
          descrizione:
              'Modifica il suolo creando spuntoni. Somma sempre i danni normali del mostro. @Danni+${power + 8} Fisico\n$quest',
          danni: power + 8,
          equipaggiata: true,
        ),
        CharacterSkill(
          nome: 'Buchi',
          tipo: 'Skill mostro Follia',
          costo: '1 azione',
          cooldown: '3 turni',
          descrizione:
              'Apre buchi e pendenze sotto i bersagli: svantaggio agli avversari finche il suolo resta instabile.\n$quest',
          equipaggiata: true,
          forme: [
            CharacterSkillForm(
              nome: 'Buchi',
              tipo: 'Controllo',
              livello: 'I',
              costo: '1 azione',
              cooldown: '3 turni',
              descrizione:
                  'Il terreno cede: applica Svantaggio o Vero Svantaggio secondo la scena.',
              buff: 'Svantaggio',
            ),
          ],
        ),
        CharacterSkill(
          nome: 'Muro difensivo',
          tipo: 'Skill mostro Follia',
          costo: '1 azione',
          cooldown: '3 turni',
          descrizione:
              'Alza il suolo come muro trasparente e carnoso. @Difesa+${power + 12} Fisico @CM+${max(3, grade + 3)}\n$quest',
          difesa: power + 12,
          equipaggiata: true,
        ),
      ];
    }

    return [
      CharacterSkill(
        nome: 'Pensiero pesante',
        tipo: 'Skill mostro Follia',
        costo: 'Oculum/Follia',
        cooldown: '2 turni',
        descrizione:
            'Si connette ai pensieri altrui. I danni normali del mostro si sommano sempre ai danni della skill. @Danni+10 Psichico\n$quest',
        danni: 10,
        equipaggiata: true,
        forme: [
          CharacterSkillForm(
            nome: 'Pensiero pesante I',
            tipo: 'Psichico',
            livello: 'I',
            costo: '1 Oculum',
            cooldown: '2 turni',
            descrizione:
                'Ti connetti ai pensieri altrui: se falliscono prendono 1 Follia e 10 danni + danni normali.',
            danni: '@Danni+10 Psichico',
          ),
          CharacterSkillForm(
            nome: 'Pensiero pesante II',
            tipo: 'Psichico',
            livello: 'II',
            costo: '2 Oculum',
            cooldown: '3 turni',
            descrizione:
                'Pensieri intrusivi: Vero Svantaggio a tutti, 2 Follia e @Danni+16 Psichico se riesci. Se il tiro fallisce: 3 danni e 1 Follia, salvo critico positivo.',
            danni: '@Danni+16 Psichico',
            buff: 'Vero Svantaggio',
          ),
          CharacterSkillForm(
            nome: 'Pensiero pesante III',
            tipo: 'Psichico',
            livello: 'III',
            costo: '3 Oculum',
            cooldown: '4 turni',
            descrizione:
                'Pensieri intrusivi estremi: Vero Svantaggio a tutti, 2 Follia e @Danni+16 Psichico se riesci. Se fallisci: 3 danni e 1 Follia salvo critico negativo; con critico positivo metti 3 Follia e Svantaggio Oculum.',
            danni: '@Danni+16 Psichico',
            buff: 'Vero Svantaggio; Svantaggio Oculum su critico positivo',
          ),
        ],
      ),
    ];
  }

  CharacterArt generatedFolliaEntityArt({
    required int level,
    required int grade,
    required String kind,
  }) {
    final power = max(10, level + grade * 6);
    final normalizedKind = oculumNormalizeText(kind);
    if (normalizedKind.contains('tre donne')) {
      return CharacterArt(
        nome: 'Illness Art - Le Tre Donne',
        tipo: 'illness',
        descrizione:
            'Art errata da Follia. Corpo trasparente, tank a tre vite, controllo del suolo. Le skill hanno come quest il livello stesso del mostro.',
        openName: 'Tre vite riflesse',
        openDescription:
            'Quando una testa cade o il corpo perde una vita, la luce si riflette nella trasparenza e il terreno cambia forma.',
        openBuff: '@Stats+5 @Difesa+${power + 15} Fisico',
        openSkill:
            'Alla perdita di una vita puo creare subito Spuntoni, Buchi o Muro difensivo.',
        skills: [
          ArtSkill(
            nome: 'Spuntoni',
            livello: 0,
            evo1:
                'I/ Il suolo fa spuntoni. Somma danni normali. @Danni+${power + 8} Fisico',
            evo2:
                'II/ Spuntoni concatenati: bersagli vicini prendono svantaggio se si muovono.',
            evo3:
                'III/ Il terreno resta minaccioso fino a fine round. @Danni+${power + 18} Fisico',
            danni: power + 8,
          ),
          ArtSkill(
            nome: 'Buchi',
            livello: 0,
            evo1: 'I/ Buchi nel suolo: svantaggio agli avversari.',
            evo2:
                'II/ Vero Svantaggio se il bersaglio corre, carica o difende male.',
            evo3:
                'III/ La zona diventa trappola fino a fine scena se non viene stabilizzata.',
          ),
          ArtSkill(
            nome: 'Muro difensivo',
            livello: 0,
            evo1: 'I/ Muro di suolo trasparente. @Difesa+${power + 12} Fisico',
            evo2:
                'II/ Il muro spinge e copre una testa. @CM+${max(3, grade + 3)}',
            evo3: 'III/ Il muro protegge tutte e tre le vite per un turno.',
            difesa: power + 12,
          ),
        ],
      );
    }

    return CharacterArt(
      nome: 'Illness Art - Apertura Mentale',
      tipo: 'illness',
      descrizione:
          'Art errata da Follia: creatura trasparente, inquietante e vista solo quando la Follia apre la percezione.',
      openName: 'Apertura Mentale',
      openDescription:
          'La testa del bambino si spacca in due: cervello, larve e parassiti si mostrano. Nasce un punto debole, ma il mostro ottiene +50 danni psichici.',
      openBuff: '@Stats+5 @Danni+50 Psichico',
      openSkill:
          'Quando viene colpito nel punto debole ottiene +5 Materia e fa un tiro su Materia: chi fallisce viene infettato e si trasforma entro 9 ore, salvo cura magica.',
      skills: [
        ArtSkill(
          nome: 'Pensiero pesante',
          livello: 0,
          evo1:
              'I/ Connessione mentale: se falliscono prendono 1 Follia e @Danni+10 Psichico, sommando sempre i danni normali.',
          evo2:
              'II/ Pensieri intrusivi: Vero Svantaggio a tutti, 2 Follia e @Danni+16 Psichico se riesci. Se fallisci: 3 danni e 1 Follia salvo critico positivo.',
          evo3:
              'III/ Pensieri intrusivi estremi: come II, ma con critico positivo metti 3 Follia e Svantaggio Oculum; con critico negativo eviti il backlash.',
          danni: 16,
        ),
      ],
    );
  }

  CharacterArt? generatedEntityArt({
    required String mode,
    required List<String> elements,
    required int level,
    required int grade,
    required String kind,
  }) {
    if (mode == 'none') return null;
    if (mode == 'illness' || isFolliaGhostText(kind)) {
      return generatedFolliaEntityArt(level: level, grade: grade, kind: kind);
    }
    final skillCount = mode == 'grimorio' ? 6 : 3;
    final artElements = {
      ...elements,
      'fuoco',
      'gelo',
      'fulmine',
      'sangue',
      'sonoro',
      'vuoto',
    }.take(skillCount).toList();
    final artName = switch (mode) {
      'martial' => 'Martial Art del $kind',
      'oculum' => 'Oculum Art del $kind',
      'emblem' => 'Emblem Art del $kind',
      'defiled' => 'Defiled Art del $kind',
      'null' => 'Null Art - Obliterato',
      'grimorio' => 'Grimorio del $kind',
      _ => 'Art del $kind',
    };
    return CharacterArt(
      nome: artName,
      tipo: mode,
      descrizione: mode == 'null'
          ? 'Cancella cio che uccide o disintegra dall esistenza e dal ricordo.'
          : 'Art generata in base alla descrizione del mostro. Modificabile dal Master.',
      openName: mode == 'grimorio' ? 'Sei pagine vive' : 'Istinto della forma',
      openDescription: mode == 'grimorio'
          ? 'Contiene sei skill di elementi diversi.'
          : 'La forma si adatta al combattimento.',
      openBuff: mode == 'null'
          ? '@Danni+${max(10, level + grade * 6)} Vuoto'
          : '@Danni+${max(3, level ~/ 2 + grade * 3)} ${artElements.first}',
      openSkill: mode == 'grimorio'
          ? 'Il grimorio cambia pagina quando il bersaglio resiste.'
          : 'Combo naturale fra skill generate.',
      skills: [
        for (var i = 0; i < skillCount; i++)
          ArtSkill(
            nome: oculumMonsterTechniqueName(artElements[i], i),
            livello: 0,
            evo1:
                'Richiede livello ${max(0, level ~/ 3)}\nI · ${oculumMonsterTechniqueName(artElements[i], i)}: concentri il colpo su un bersaglio a portata. @Danni+${max(5, level + i * 2)} ${artElements[i]} (${1 + level ~/ 10 + i}/${4 + level ~/ 10 + i} Oculum)',
            evo2:
                'Richiede livello ${max(3, level ~/ 3 + 3)}\nII · Segui il primo affondo e costringi il bersaglio a cederti spazio; puoi avanzare nella posizione che lascia libera. @Danni+${max(8, level * 2 + i * 3)} ${artElements[i]} (${3 + level ~/ 10 + i}/${7 + level ~/ 10 + i} Oculum)',
            evo3:
                'Richiede livello ${max(6, level ~/ 3 + 6)}\nIII · Scarichi tutta la forza della tecnica: il bersaglio colpito deve scegliere se arretrare o cadere a terra. @Danni+${max(12, level * 3 + grade * 6 + i * 4)} ${artElements[i]} (${6 + level ~/ 10 + i}/${12 + level ~/ 10 + i} Oculum)',
            danni: max(1, level + grade * 6 + i),
          ),
      ],
    );
  }

  MonsterBookEntry? monsterBookEntryForGeneratedEntity(
    String description,
    String name,
  ) => oculumMonsterBookEntryForGeneratedEntity(description, name);

  bool _monsterIdentityMatches(MonsterBookEntry monster, String text) =>
      _oculumGeneratedMonsterIdentities(monster).any(text.contains);

  String generatedEntityNotes({
    required String name,
    required String kind,
    required String description,
    required List<String> elements,
    required String defenseElement,
    required String artMode,
    MonsterBookEntry? monster,
  }) {
    final base = description.trim().isEmpty
        ? 'Creatura generata dal Master: corpo instabile, presenza ostile, comportamento modificabile.'
        : description.trim();
    final readableSkills = monster?.skillIds
        .map(systemMonsterReadableId)
        .join(', ');
    final readableDrops = monster?.dropIds
        .map(systemMonsterReadableId)
        .join(', ');
    final weaponLine = monster == null
        ? 'Armi: gestibili dal Master in base alla forma.'
        : monster.canWieldWeapons
        ? 'Armi: puo impugnare ${monster.weaponTags.join(', ')}. Armature: ${monster.armorTags.isEmpty ? 'nessuna preferenza' : monster.armorTags.join(', ')}.'
        : 'Armi: non impugna armi, usa corpo, forma o poteri naturali.';
    final spriteLine = monster == null
        ? 'Token: se il nome coincide con un mostro del bestiario viene usato lo sprite pre-caricato.'
        : 'Token: ${monsterSpriteAssetPaths(monster).length} forma/e pre-caricate per questa creatura.';
    return [
      'Descrizione del mostro: $base',
      'Tipo: $kind.',
      'Danni: ${elements.map(elementDisplayName).join(', ')}. Difesa: ${elementDisplayName(defenseElement)}.',
      weaponLine,
      if (readableSkills != null && readableSkills.isNotEmpty)
        'Abilita base: $readableSkills.',
      if (readableDrops != null && readableDrops.isNotEmpty)
        'Drop consigliati: $readableDrops.',
      'Art: $artMode. Skill e Art sono scritte ma partono disattivate; il Master puo attivarle quando servono.',
      spriteLine,
      if (isFolliaGhostText('$description $name $kind'))
        'Follia: usa questi mostri solo se il party ha Follia. Chance attuale errati ${folliaIncontroPercentuale()}%. I danni normali del mostro si sommano sempre alle skill.',
      'Spawn: puo avere @TypeSwitch, @safehp e @saveShield se la scena lo richiede.',
    ].join('\n');
  }

  Future<void> creaSchedaRapidaMaster({
    String? forcedType,
    String? fallbackName,
    String sideOverride = '',
    bool forceEnemyProfile = false,
    bool randomizzaPuntiMostro = false,
    int? livelloForzato,
    int? gradoForzato,
    Map<String, int>? statsMostroForzate,
    Random? monsterLoadoutRandom,
    String monsterVariant = 'base',
    MonsterBookEntry? monsterBookSource,
    String summonOwnerTag = '',
    String? fightCreatorScope,
    Random? fightCreatorWoundRandom,
  }) async {
    bool creatorAllowed() =>
        fightCreatorScope == null ||
        canUseFightCreator && fightCreatorScope == permissionScope;
    if (!creatorAllowed()) return;
    ensureQuickNpcSkills();
    final pawnCreatureOwner = pawnSenderTag;
    final createWithOculusRules = oculusModActive;
    final enteredName = quickSheetNameController.text.trim();
    final baseName =
        enteredName.isEmpty ||
            (enteredName == '???' && monsterBookSource != null)
        ? (fallbackName?.trim().isNotEmpty == true
              ? fallbackName!.trim()
              : monsterBookSource?.nameIt ?? '???')
        : enteredName;
    final enteredDescription = cleanUiText(
      quickSheetDescriptionController.text,
    ).trim();
    final description = enteredDescription.isEmpty && monsterBookSource != null
        ? systemMonsterGeneratorDescription(monsterBookSource)
        : enteredDescription;
    final humanoidSource =
        monsterBookSource ??
        monsterBookEntryForGeneratedEntity(description, baseName);
    final selectedType = humanoidSource?.isNpc == true
        ? 'NPC'
        : (forcedType ?? quickSheetType);
    final statGenerationType =
        '${humanoidSource?.encounterRules['creationStatType'] ?? selectedType}';
    final generationSide = sideOverride.trim().isNotEmpty
        ? sideOverride
        : (humanoidSource?.generationSide ?? '');
    final enemyProfile =
        forceEnemyProfile ||
        isEnemyTypeName(selectedType) ||
        generationSide.trim().toLowerCase() == 'enemy';
    final count = readIntValue(
      quickSheetCountController.text,
      fallback: 1,
    ).clamp(1, 10).toInt();
    if (!haPermessiMaster &&
        isFolliaGhostText('$description $baseName') &&
        !folliaGeneratoreSbloccato()) {
      setState(() {
        risultato = t(
          'Generatore Follia bloccato: serve almeno 1 Follia nel party.',
          'Madness generator locked: the party needs at least 1 Madness.',
        );
        aggiungiLog(risultato);
      });
      return;
    }
    final createdNames = <String>[];
    OculumHumanoidChoice? humanoidChoice;
    if (!createWithOculusRules &&
        humanoidSource?.isNpc != true &&
        oculumIsHumanoid(selectedType, description, humanoidSource)) {
      final previewLevel =
          livelloForzato ?? max(0, leggiNumero(quickSheetLevelController));
      final previewGrade =
          gradoForzato ?? max(0, leggiNumero(quickSheetGradeController));
      final previewStats = balancedQuickSheetStats(
        statGenerationType,
        forceEnemyProfile: enemyProfile,
        level: previewLevel,
        grade: previewGrade,
        description: '$description $baseName',
      );
      final budget = [
        'resilienza',
        'volonta',
        'materia',
        'oculum',
      ].fold<int>(0, (sum, key) => sum + (previewStats[key] ?? 0));
      humanoidChoice = await askHumanoidRole(
        budget,
        initialName: baseName,
        initialLevel: previewLevel,
        initialArtMode: generatedArtModeForDescription(description),
        budgetAtLevel: (level) {
          final stats = balancedQuickSheetStats(
            statGenerationType,
            forceEnemyProfile: enemyProfile,
            level: level,
            grade: previewGrade,
            description: '$description $baseName',
          );
          return [
            'resilienza',
            'volonta',
            'materia',
            'oculum',
          ].fold<int>(0, (sum, key) => sum + (stats[key] ?? 0));
        },
      );
      if (humanoidChoice == null || !mounted) return;
    }
    if (!creatorAllowed()) return;

    String nextGeneratedSheetName(String requested) {
      final clean = requested.trim().isEmpty ? 'Mostro' : requested.trim();
      final used = <String>{
        for (final sheet in schedePersonaggio)
          '${sheet['nome'] ?? ''}'.trim().toLowerCase(),
      };
      if (!used.contains(clean.toLowerCase())) return clean;
      var suffix = 2;
      while (used.contains('$clean $suffix'.toLowerCase())) {
        suffix++;
      }
      return '$clean $suffix';
    }

    for (var i = 0; i < count; i++) {
      final chosenName = humanoidChoice?.name.isNotEmpty == true
          ? humanoidChoice!.name
          : baseName;
      final requestedName = count == 1 ? chosenName : '$chosenName ${i + 1}';
      var nome = nextGeneratedSheetName(requestedName);
      var matchedMonster =
          monsterBookSource ??
          monsterBookEntryForGeneratedEntity(description, nome);
      if (const {
            'scostubanditi',
            'granscostumato',
          }.contains(matchedMonster?.id) &&
          Random.secure().nextInt(100) < 10) {
        matchedMonster = monsterById('${matchedMonster!.id}_empatico');
        if (matchedMonster != null) {
          nome = nextGeneratedSheetName(matchedMonster.nameIt);
        }
      }
      if (matchedMonster?.id == oculumMudBoarCycleId) {
        final form = oculumMudBoarVariantForRoll(
          Random.secure().nextInt(100) + 1,
        );
        if (form != oculumMudBoarCycleId) {
          final rare = monsterById(form);
          if (rare != null) {
            matchedMonster = rare;
            nome = nextGeneratedSheetName(rare.nameIt);
          }
        }
      }
      if (matchedMonster?.id == 'uomo_maschera') {
        matchedMonster = monsterById(
          const [
            'uomo_maschera_verde',
            'uomo_maschera_rossa',
            'uomo_maschera_blu',
            'uomo_maschera_viola',
          ][Random.secure().nextInt(4)],
        );
      }
      // I preset che dichiarano il livello 0 non sono proposte casuali del
      // generatore: il Bestiario ne conserva esattamente la base richiesta.
      final levelZeroPreset = matchedMonster?.stats['level'] == 0;
      final livello =
          humanoidChoice?.level ??
          livelloForzato ??
          (quickSheetLevelController.text.trim().isNotEmpty
              ? max(0, leggiNumero(quickSheetLevelController))
              : (levelZeroPreset ? 0 : suggestedQuickSheetLevel(enemyProfile)));
      final grado =
          selectedType.toLowerCase().contains('mostro') ||
              matchedMonster != null
          ? oculumGradeForLevel(livello)
          : (gradoForzato ?? max(0, leggiNumero(quickSheetGradeController)));
      final generatedStats =
          statsMostroForzate ??
          (levelZeroPreset
              ? <String, int>{
                  'resilienza': matchedMonster?.stats['resilienza'] ?? 3,
                  'volonta': matchedMonster?.stats['volonta'] ?? 1,
                  'materia': matchedMonster?.stats['materia'] ?? 0,
                  'oculum': matchedMonster?.stats['oculum'] ?? 1,
                }
              : balancedQuickSheetStats(
                  statGenerationType,
                  forceEnemyProfile: enemyProfile,
                  level: livello,
                  grade: grado,
                  description: '$description $nome',
                ));
      final monsterPointBudget = quickMonsterStatBudget(
        statGenerationType,
        livello,
        grado,
      );
      final usesFixedLevelZeroBase = levelZeroPreset && livello == 0;
      final randomizedMonsterStats =
          randomizzaPuntiMostro &&
              !usesFixedLevelZeroBase &&
              monsterPointBudget > 0
          ? randomQuickMonsterStats(
              monsterPointBudget,
              hint: '$description $nome',
            )
          : null;
      final normalizedVariant = switch (monsterVariant.trim().toLowerCase()) {
        'predatore' => 'predatore',
        'elite' => 'elite',
        _ => 'base',
      };
      final variantMultiplier = switch (normalizedVariant) {
        'predatore' => 1.45,
        'elite' => 2.05,
        _ => 1.0,
      };
      final variantLabel = switch (normalizedVariant) {
        'predatore' => 'Variante Predatore',
        'elite' => 'Variante Élite',
        _ => 'Variante Base',
      };
      // Ogni voce del Bestiario porta una firma differente nelle sue varianti:
      // niente tre copie identiche con un semplice moltiplicatore di numeri.
      final variantSeed = (matchedMonster?.id ?? baseName).hashCode.abs();
      const variantElements = [
        'fuoco',
        'ghiaccio',
        'fulmine',
        'ombra',
        'terra',
      ];
      const predatoryStyles = [
        'assalto in caccia',
        'imboscata laterale',
        'balzo spezzadifesa',
        'inseguimento feroce',
        'morsa di pressione',
      ];
      const eliteStyles = [
        'scarica concentrata',
        'onda di rottura',
        'campo persecutorio',
        'colpo a catena',
        'guardia offensiva',
      ];
      final variantStyle = normalizedVariant == 'predatore'
          ? predatoryStyles[variantSeed % predatoryStyles.length]
          : normalizedVariant == 'elite'
          ? eliteStyles[variantSeed % eliteStyles.length]
          : '';
      final variantElement = switch (normalizedVariant) {
        'predatore' => variantElements[variantSeed % variantElements.length],
        'elite' => variantElements[(variantSeed + 2) % variantElements.length],
        _ => '',
      };
      final elements = <String>{
        if (selectedType.toLowerCase() == 'npc' && matchedMonster == null)
          quickNpcSkillElement
        else if (monsterBookSource != null &&
            monsterBookSource.elementId.trim().isNotEmpty)
          monsterBookSource.elementId
        else if (quickSheetElementController.text.trim().isNotEmpty)
          quickSheetElementController.text.trim()
        else
          ...generatedEntityElements(description, nome),
        if (variantElement.isNotEmpty) variantElement,
      }.toList(growable: false);
      final defenseElement = elements.length > 1
          ? elements.last
          : elements.first;
      final kind =
          matchedMonster?.nameIt ??
          generatedEntityKind(description, nome, selectedType);
      final artMode = matchedMonster == null
          ? (humanoidChoice?.artMode ??
                generatedArtModeForDescription(description))
          : systemMonsterPresetArtMode(matchedMonster);
      final outfit = !createWithOculusRules &&
              selectedType == 'Personaggio' &&
              monsterBookSource == null &&
              matchedMonster == null &&
              fightCreatorScope == null &&
              summonOwnerTag.isEmpty &&
              !enemyProfile
          ? _quickOutfit(livello, description)
          : null;
      await creaNuovaSchedaPersonaggio(
        nome: nome,
        tipo: selectedType,
        prepareRite: outfit != null,
        livello: livello,
        grado: grado,
        aggiungiAlMasterParty: true,
        summonOwnerTag: summonOwnerTag,
        masterOnlyDraft: fightCreatorScope != null,
      );

      setState(() {
        final effectiveStats = randomizedMonsterStats ?? generatedStats;
        conditionImmunities
          ..clear()
          ..addAll(
            matchedMonster?.id == 'legno_marcio' ||
                    matchedMonster?.id.startsWith('legno_marcio_variante_') ==
                        true
                ? const ['rinsecchito']
                : const <String>[],
          );
        int variantStat(String key) =>
            max(0, ((effectiveStats[key] ?? 0) * variantMultiplier).round());
        resilienzaController.text = '${variantStat('resilienza')}';
        volontaController.text = '${variantStat('volonta')}';
        materiaController.text = '${variantStat('materia')}';
        oculumController.text = '${variantStat('oculum')}';
        monsterStatPoints =
            randomizedMonsterStats == null && statsMostroForzate == null
            ? monsterPointBudget
            : 0;
        if (usesFixedLevelZeroBase) {
          difesaRapidaController.text =
              '${((matchedMonster?.stats['defense'] ?? 0) * variantMultiplier).round()}';
          scudoController.text =
              '${((matchedMonster?.stats['shield'] ?? 0) * variantMultiplier).round()}';
          scudoCriticoController.text =
              '${matchedMonster?.stats['criticalShield'] ?? 0}';
          if (kind == 'Serafino') {
            scudoOculumMaxController.text = '0';
            scudoOculumController.text = '0';
          }
        } else if (statGenerationType.toLowerCase().contains('mostro')) {
          // Crescita intrinseca: danno, difesa e punti extra sono separati
          // dalle Art e dai Titoli, perciò non alterano le loro formule.
          attaccoRapidoController.text =
              '${(max(0, livello * 5) * variantMultiplier).round()}';
          difesaRapidaController.text =
              '${(max(0, livello * 3) * variantMultiplier).round()}';
          if (kind == 'Angelo Fustigatore') {
            attaccoRapidoController.text =
                '${max(0, livello * 5 + (livello ~/ 6) * 50)}';
            difesaRapidaController.text =
                '${max(0, livello * 3 + (livello ~/ 5) * 20)}';
          }
          if (kind == 'Serafino') {
            scudoCriticoController.text = '2';
            scudoOculumMaxController.text = '${livello * 5}';
            scudoOculumController.text = '${livello * 5}';
          }
        }
        if (matchedMonster?.id == 'cavaliere_non_ritorno') {
          scudoCriticoController.text =
              '${matchedMonster!.stats['criticalShield']}';
          schivateOculumBonus = max(
            0,
            (matchedMonster.stats['oculumDodge'] ?? 0) - schivataOculumBase(),
          );
        }
        quickSheetType = selectedType;
        final normalizedSide = generationSide.trim().toLowerCase();
        if (normalizedSide == 'enemy' ||
            normalizedSide == 'ally' ||
            normalizedSide == 'neutral') {
          schedePersonaggio[schedaCorrente]['masterSideOverride'] =
              normalizedSide;
        } else if (enemyProfile) {
          schedePersonaggio[schedaCorrente]['masterSideOverride'] = 'enemy';
        }
        backgroundController.text = generatedEntityNotes(
          name: nome,
          kind: kind,
          description: description,
          elements: elements,
          defenseElement: defenseElement,
          artMode: artMode,
          monster: matchedMonster,
        );
        if (normalizedVariant != 'base') {
          backgroundController.text =
              '$variantLabel — $variantStyle: creatura rinforzata del Bestiario con affinità ${elementDisplayName(variantElement)}.\n${backgroundController.text}';
        }
        notePersonaggioController.text = backgroundController.text;
        if (matchedMonster != null) {
          schedePersonaggio[schedaCorrente]['monsterBookSourceId'] =
              matchedMonster.id;
          if (matchedMonster.stats['elementalResistancePreset'] == 1) {
            incomingDamagePresets
              ..clear()
              ..addEntries(
                allDamageElementIds().map(
                  (element) => MapEntry(element, 'Resistenza'),
                ),
              );
            schedePersonaggio[schedaCorrente]['combatElementalAdaptation'] =
                <String, dynamic>{
                  'version': 1,
                  'kind': 'boss',
                  'resistanceByElement': <String, int>{},
                  'collectedElements': <String>[],
                  'lastElement': '',
                };
          }
          inventario
            ..clear()
            ..addAll([
              for (final item in matchedMonster.inventoryItems)
                InventoryItem.fromJson(Map<String, dynamic>.from(item)),
            ]);
        }
        buffMalusRapidiController.text = [
          '@TypeSwitch ${elementDisplayName(elements.first)}',
          '@safehp',
          '@saveShield+${max(1, livello + grado * 6)}',
          for (var e = 0; e < elements.length; e++)
            '@Danni+${max(1, livello + grado * 6 + e * 3)} ${elementDisplayName(elements[e])}',
          '@Difesa+${max(1, livello ~/ 2 + grado * 6)} ${elementDisplayName(defenseElement)}',
          if (normalizedVariant == 'predatore')
            '@VC+3 @ReazioneVeloce+1 @Danni+${max(8, livello * 3 + 8)} ${elementDisplayName(variantElement)}',
          if (normalizedVariant == 'elite')
            '@VC+5 @CM+4 @Reazione+1 @ReazioneVeloce+1 @Danni+${max(18, livello * 6 + 18)} ${elementDisplayName(variantElement)} @Difesa+${max(12, livello * 3 + 12)} ${elementDisplayName(variantElement)}',
          if (matchedMonster?.stats['damageBonus'] == 15) '@Danni+15',
          if (matchedMonster?.stats['defenseBonus'] == 5) '@Difesa+5',
          if (usesFixedLevelZeroBase &&
              (matchedMonster?.stats['resistancePercent'] ?? 0) > 0)
            '@Resistenza+${matchedMonster!.stats['resistancePercent']}% Colpi'
          else if (!usesFixedLevelZeroBase && kind == 'Serafino')
            '@Resistenza+60% Colpi',
        ].join(' ');

        skills
          ..clear()
          ..addAll([
            for (var s = 0; s < max(1, min(3, elements.length + 1)); s++)
              generatedEntitySkill(
                name: nome,
                element: elements[s % elements.length],
                level: livello,
                grade: grado,
                index: s + 1,
                defensive: s == 1,
              ),
          ]);

        if (kind == 'Arcangelo') {
          skills
            ..clear()
            ..addAll([
              CharacterSkill(
                nome: 'Colpo Arcangelo',
                tipo: 'Skill angelica',
                costo: '4 Oculum',
                cooldown: '2 turni',
                descrizione:
                    'I/colpo di luce; II/linea corta; III/pressione su un bersaglio giudicato.',
                danni: 25,
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Guardia Arcangelo',
                tipo: 'Skill angelica',
                costo: '3 Oculum',
                cooldown: '3 turni',
                descrizione:
                    'I/copertura; II/copertura del gruppo vicino; III/risposta protettiva dopo il primo colpo.',
                difesa: 45,
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Ordine Arcangelo',
                tipo: 'Skill angelica',
                costo: '2 Volontà',
                cooldown: '3 turni',
                descrizione:
                    'I/un alleato si muove o si difende; II/due alleati; III/neghi una reazione nemica.',
                equipaggiata: true,
              ),
            ]);
        } else if (kind == 'Pinepine') {
          skills
            ..clear()
            ..add(
              CharacterSkill(
                nome: 'Pelle di Pigna',
                tipo: 'Passiva mostro',
                costo: 'Passivo',
                cooldown: 'Sempre',
                descrizione:
                    'Dimezza i danni non di Fuoco. Se il Fuoco colpisce il Pinepine, la pelle esplode: anche il Pinepine subisce i danni dell’esplosione, pari alla sua Vita rimanente + Danni, insieme a tutte le creature entro 2 metri, alleati inclusi. Punto debole nella squama tenera della pigna integra; fragile al Fuoco. Con critico sul drop: Scudo Pigna +20.',
                equipaggiata: true,
              ),
            );
        } else if (kind == 'Demone Glaciale Minore') {
          skills
            ..clear()
            ..add(
              CharacterSkill(
                nome: 'Sangue Freddo',
                tipo: 'Passiva mostro',
                costo: 'Passivo',
                cooldown: 'Sempre',
                descrizione:
                    'Ricordo Vitale base. Chi lo ferisce in ravvicinato riceve Congelamento.',
                equipaggiata: true,
              ),
            );
        } else if (kind == 'Demone Glaciale Intermedio') {
          skills
            ..clear()
            ..add(
              CharacterSkill(
                nome: 'Raggio Congelante',
                tipo: 'Skill Oculum',
                costo: '4 Oculum',
                cooldown: '2 turni',
                descrizione:
                    'I/raggio a distanza e Congelamento; II/due raggi; III/linea lunga che rende il bersaglio esposto.',
                danni: 30,
                equipaggiata: true,
              ),
            );
        } else if (kind == 'Demone Glaciale Maggiore') {
          skills
            ..clear()
            ..add(
              CharacterSkill(
                nome: 'Open: Tempo Ghiacciato',
                tipo: 'Open mostro',
                costo: '15 Oculum',
                cooldown: '6 turni',
                descrizione:
                    'Congela il tempo per un turno: tutti vedono e sentono tutto; il danno accumulato arriva insieme alla fine. Le difese attivate prima restano valide.',
                equipaggiata: true,
              ),
            );
        } else if (kind == 'Goblin Killer') {
          skills
            ..clear()
            ..add(
              CharacterSkill(
                nome: 'Finitore',
                tipo: 'Passiva mostro',
                costo: 'Passivo',
                cooldown: 'Dopo un uccisione',
                descrizione:
                    'Dopo aver abbattuto una creatura, recupera tutta la Vita.',
                equipaggiata: true,
              ),
            );
        } else if (kind == 'Angelo Fustigatore') {
          skills
            ..clear()
            ..addAll([
              CharacterSkill(
                nome: 'Frusta del Giudizio',
                tipo: 'Skill angelica',
                costo: '1 azione',
                cooldown: '2 turni',
                descrizione:
                    'I/colpo di frusta di luce; II/raggiunge due nemici vicini; III/il giudicato subisce anche la pressione dell ala. Ogni 6 livelli: +50 Danni base.',
                danni: 10,
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Giudizio Fustigatore',
                tipo: 'Skill angelica',
                costo: '1 Volontà',
                cooldown: '3 turni',
                descrizione:
                    'I/marchi un bersaglio; II/la marca riduce Difesa; III/esplode se ferisce un alleato. Ogni 5 livelli: +20 Difesa base.',
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Guardia d Ali',
                tipo: 'Reazione angelica',
                costo: '1 Scudo Critico',
                cooldown: '1 turno',
                descrizione:
                    'I/consumi lo Scudo Critico per proteggerti; II/proteggi anche un alleato vicino; III/respingi chi forza la guardia.',
                equipaggiata: true,
              ),
            ]);
        } else if (kind == 'Angelo Protettore') {
          skills
            ..clear()
            ..addAll([
              CharacterSkill(
                nome: 'Intercettazione Celeste',
                tipo: 'Reazione angelica',
                costo: '1 reazione',
                cooldown: '1 turno',
                descrizione:
                    'I/prendi su di te il prossimo danno diretto a un compagno; II/per due compagni vicini; III/il danno trasferito usa normalmente la tua Difesa e i tuoi Scudi.',
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Muro d Ali',
                tipo: 'Skill angelica',
                costo: '2 Materia',
                cooldown: '3 turni',
                descrizione:
                    'I/copertura per un alleato; II/per una linea; III/chi attraversa perde la reazione, ma l Angelo resta esposto sul lato opposto.',
                difesa: 30,
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Voto Protettore',
                tipo: 'Passiva angelica',
                costo: 'Passivo',
                cooldown: 'Sempre',
                descrizione:
                    'I/scegli un compagno da custodire; II/ottieni vantaggio quando intercetti per lui; III/una volta per scontro puoi prendere il colpo che lo abbatterebbe.',
                equipaggiata: true,
              ),
            ]);
        } else if (kind == 'Serafino') {
          skills
            ..clear()
            ..addAll([
              CharacterSkill(
                nome: 'Lancia delle Ali',
                tipo: 'Skill angelica',
                costo: '5 Oculum',
                cooldown: '2 turni',
                descrizione:
                    'I/colpo di luce a distanza; II/attraversa una linea; III/divide l area, ma richiede una linea visibile.',
                danni: 35,
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Comando dell Aureola',
                tipo: 'Skill angelica',
                costo: '4 Oculum',
                cooldown: '3 turni',
                descrizione:
                    'I/ordini a un alleato di muoversi o difendersi; II/due alleati; III/annulli una reazione nemica nella zona, ma diventi il bersaglio evidente.',
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Egida delle Sei Ali',
                tipo: 'Skill angelica',
                costo: '8 Oculum',
                cooldown: '5 turni',
                descrizione:
                    'I/crei una difesa celeste; II/copre il gruppo vicino; III/la prima offensiva contro l egida viene respinta e l egida termina.',
                difesa: 80,
                equipaggiata: true,
              ),
            ]);
        } else if (kind == 'Scheletro Bombarolo') {
          skills
            ..clear()
            ..addAll([
              CharacterSkill(
                nome: 'Bomba d Osso',
                tipo: 'Skill mostro',
                costo: '1 azione',
                cooldown: '2 turni',
                descrizione:
                    'I/lanci una bomba in una piccola area: danno semi-letale pari al 35% della Vita attuale; II/45%; III/50% in area media. Non riduce mai un bersaglio sotto 1 Vita.',
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Anello di Schegge',
                tipo: 'Skill mostro',
                costo: '1 azione',
                cooldown: '3 turni',
                descrizione:
                    'I/schegge in area: 25% della Vita attuale; II/35% e rallenta; III/45%, lasciandoti scoperto dopo il lancio. Ogni bersaglio resta almeno a 1 Vita.',
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Ultima Esplosione',
                tipo: 'Reazione mostro',
                costo: 'Quando sei quasi distrutto',
                cooldown: '1 volta',
                descrizione:
                    'I/detonazione 30% Vita attuale nell area; II/40%; III/50%. È sempre semi-letale e non può abbattere direttamente.',
                equipaggiata: true,
              ),
            ]);
        } else if (kind == 'L Osservatore') {
          skills
            ..clear()
            ..addAll([
              CharacterSkill(
                nome: 'Copia Testimoniata',
                tipo: 'Skill mostro',
                costo: '1 azione dopo aver visto una Skill',
                cooldown: '1 turno',
                descrizione:
                    'I/copi la Skill vista più recente; II/la conservi per due usi; III/copi anche una Forma. Usa Copia / invia Skill sulla Skill osservata per conservarne testo, costo e limiti nella scheda dell Osservatore.',
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Analisi Bianca',
                tipo: 'Skill mostro',
                costo: '1 azione',
                cooldown: '2 turni',
                descrizione:
                    'I/scopri costo e limite di una Skill vista; II/ottieni vantaggio per copiarla; III/scopri anche la condizione che la interrompe, restando fermo a osservare.',
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Replica',
                tipo: 'Skill mostro',
                costo: 'Costo della Skill copiata',
                cooldown: 'come la Skill copiata',
                descrizione:
                    'I/usi una Skill copiata; II/ne alterni due viste diverse; III/combini due copie compatibili, pagando entrambi i costi e rispettando tutti i limiti originali.',
                equipaggiata: true,
              ),
            ]);
        } else if (kind == 'L Immortale') {
          skills
            ..clear()
            ..addAll([
              CharacterSkill(
                nome: 'Mietitura Vitale',
                tipo: 'Passiva mostro',
                costo: 'Passivo',
                cooldown: 'Sempre',
                descrizione:
                    'Ogni danno realmente arrivato alla Vita del bersaglio cura l Immortale dello stesso valore. Il danno assorbito da Scudo, Scudo Oculum o HP temporanei non conta. Registra il danno alla Vita e usa Cura per lo stesso totale.',
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Taglio Incessante',
                tipo: 'Skill mostro',
                costo: '1 azione',
                cooldown: '2 turni',
                descrizione:
                    'I/colpisci e attivi Mietitura Vitale sul danno alla Vita; II/se raggiungi la Vita insegui il bersaglio; III/contro un bersaglio già ferito aumenti la pressione senza ignorare Scudi o Difesa.',
                danni: max(8, livello * 5 + 8),
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Posa Imperitura',
                tipo: 'Skill mostro',
                costo: '1 azione',
                cooldown: '3 turni',
                descrizione:
                    'I/la prima Mietitura del turno concede +10 Difesa; II/+20; III/+30, ma rinunci alle reazioni mentre la mantieni.',
                difesa: 10,
                equipaggiata: true,
              ),
            ]);
        } else if (kind == 'Demone Minore') {
          skills
            ..clear()
            ..addAll([
              CharacterSkill(
                nome: 'Corpo Indurito',
                tipo: 'Skill Oculum',
                costo: '3 Oculum',
                cooldown: '2 turni',
                descrizione:
                    'I/ricopri il corpo di Oculum: +30 Difesa fino al tuo prossimo turno; II/+60 Difesa e respingi chi ti colpisce in mischia; III/+100 Difesa e proteggi un alleato adiacente.',
                difesa: 30,
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Guardia Istintiva',
                tipo: 'Skill Oculum',
                costo: '2 Oculum',
                cooldown: '3 turni',
                descrizione:
                    'I/crei una guardia che assorbe il prossimo colpo; II/la guardia copre anche un alleato; III/la guardia restituisce una breve onda d urto a chi la rompe.',
                difesa: 40,
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Schianto Bruto',
                tipo: 'Skill Oculum',
                costo: '4 Oculum',
                cooldown: '2 turni',
                descrizione:
                    'I/potenzi il pugno e infliggi +20 danni; II/+45 danni e sbilanci; III/+80 danni, ma dopo il colpo non puoi mantenere Corpo Indurito nello stesso turno.',
                danni: 20,
                equipaggiata: true,
              ),
            ]);
        } else if (kind == 'Demone Intermedio') {
          skills
            ..clear()
            ..addAll([
              CharacterSkill(
                nome: 'Fame Corazzata',
                tipo: 'Skill Oculum',
                costo: '4 Oculum',
                cooldown: '2 turni',
                descrizione:
                    'I/+40 Difesa; II/+75 Difesa e il primo colpo subito alimenta la tua prossima sfera; III/+120 Difesa e non puoi essere spostato facilmente.',
                difesa: 40,
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Sfera di Difesa',
                tipo: 'Skill Oculum',
                costo: '6 Oculum',
                cooldown: '3 turni',
                descrizione:
                    'I/crei una sfera che assorbe 50 danni; II/assorbe 100 e copre un alleato; III/assorbe 160 e ferisce chi la attraversa.',
                difesa: 50,
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Sfera di Pressione',
                tipo: 'Skill Oculum',
                costo: '7 Oculum',
                cooldown: '3 turni',
                descrizione:
                    'I/lanci una sfera: +30 danni; II/+60 danni e, con tiro positivo su Pressione, espandi l area; III/+110 danni e la sfera espansa respinge.',
                danni: 30,
                equipaggiata: true,
              ),
            ]);
        } else if (kind == 'Demone Maggiore') {
          skills
            ..clear()
            ..addAll([
              CharacterSkill(
                nome: 'Dominio Demoniaco',
                tipo: 'Skill Oculum',
                costo: '7 Oculum',
                cooldown: '3 turni',
                descrizione:
                    'I/+60 Difesa e imponi la tua presenza; II/+120 Difesa e un demone minore vicino non può sottrarsi; III/+180 Difesa e spezzi la sua guardia.',
                difesa: 60,
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Divora il Debole',
                tipo: 'Skill Oculum',
                costo: '1 azione',
                cooldown: '5 turni',
                descrizione:
                    'I/divori un demone o evocazione già sconfitto: recuperi 15 Oculum; II/recuperi 30 Oculum e 60 Scudo; III/recuperi 50 Oculum, 120 Scudo e ottieni +40 danni al prossimo colpo.',
                difesa: 60,
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Egida Infernale',
                tipo: 'Skill Oculum',
                costo: '10 Oculum',
                cooldown: '5 turni',
                descrizione:
                    'I/crei una barriera da 120 Scudo; II/da 220 Scudo e le sfere alleate resistono di più; III/da 350 Scudo e ogni nemico che la forza subisce +100 danni.',
                difesa: 120,
                equipaggiata: true,
              ),
            ]);
        }

        if (oculumNormalizeText('$description $nome').contains('patalpa')) {
          skills
            ..clear()
            ..addAll([
              CharacterSkill(
                nome: 'Generazione',
                tipo: 'Skill mostro',
                costo: '10 Oculum',
                cooldown: '1 uso ogni 3 fight',
                descrizione:
                    'Spende un azione per richiamare una Patalpa Dolce con le stats attuali del Patalpa piu debole e senza Generazione. Il budget scala col livello: 20% Resilienza, 50% Volontà, 30% Materia; nel 75% degli spawn non riceve il bonus +1 Resilienza/livello, nel 25% lo riceve. Si usa una volta ogni 3 fight completati. È una Summon: se sconfitta, il suo limite EXP è 5 + Grado per l’intero party, una sola volta; chi la richiama non riceve EXP salvo che il Fato la renda realmente ostile.',
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Palata',
                tipo: 'Skill mostro',
                costo: '1 azione',
                cooldown: '3 turni',
                descrizione:
                    'Con critico applica Stun x critico. @Danni+${max(2, livello * 2)} Fisico',
                danni: max(2, livello * 2),
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Rigenerazione sotterranea',
                tipo: 'Skill mostro',
                costo: '1 azione',
                cooldown: '2 turni',
                descrizione:
                    'Si mette per meta sotto terra: CM raddoppiata, non puo fare il tiro, rigenera 25% HP ogni turno.',
                difesa: cm(),
                equipaggiata: true,
              ),
            ]);
          notePersonaggioController.text =
              '${notePersonaggioController.text}\nDrop: [Patalpa Dolce] [250gr] [Cibo 2/1] [+1 a tutte le stats per un ora]. Con critico ottieni [Pala del Patalpa Dolce]: +4 VC, Palata, Punto Cieco -2 percezione.';
        }

        if (kind == 'Opalus') {
          skills
            ..clear()
            ..addAll([
              CharacterSkill(
                nome: 'Open Palude Opalina',
                tipo: 'Open mostro',
                costo: '4 Oculum',
                cooldown: '6 turni',
                descrizione:
                    'Trasforma la zona in palude. In palude Opalus ottiene +10 a stats rapide e @Difesa+${max(10, livello + grado * 6)} Palude.',
                difesa: max(10, livello + grado * 6),
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Riflesso Cobalto',
                tipo: 'Skill mostro',
                costo: '1 reazione',
                cooldown: '4 turni',
                descrizione:
                    'Con critico riflette parte dell attacco. @Danni+${max(8, livello + grado * 6)} Cristallo',
                danni: max(8, livello + grado * 6),
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Morso Palustre',
                tipo: 'Skill mostro',
                costo: '2 Materia',
                cooldown: '2 turni',
                descrizione:
                    'Morde e trascina nel fango. @Danni+${max(12, livello * 2 + grado * 6)} Acqua, rallenta il bersaglio.',
                danni: max(12, livello * 2 + grado * 6),
                equipaggiata: true,
              ),
            ]);
        } else if (kind == 'Ushrin') {
          skills
            ..clear()
            ..addAll([
              CharacterSkill(
                nome: 'Branco Solare',
                tipo: 'Skill mostro',
                costo: '2 Oculum',
                cooldown: '3 turni',
                descrizione:
                    'Gli Ushrin attaccano in branco. @Danni+${max(7, livello + grado * 6)} Solare per ogni piccolo gruppo vicino.',
                danni: max(7, livello + grado * 6),
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Spillo Dorato',
                tipo: 'Skill mostro',
                costo: '1 Materia',
                cooldown: '2 turni',
                descrizione:
                    'Colpisce con uno spillo di luce. @Danni+${max(9, livello * 2)} Solare, vantaggio se arriva dall alto.',
                danni: max(9, livello * 2),
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Battito Abbagliante',
                tipo: 'Skill mostro',
                costo: '3 Oculum',
                cooldown: '5 turni',
                descrizione:
                    'Le ali dorate esplodono di luce: svantaggio ai nemici che guardano, Stun con critico.',
                equipaggiata: true,
              ),
            ]);
        } else if (kind == 'Cavaliere Campana Ruggine') {
          skills
            ..clear()
            ..addAll([
              CharacterSkill(
                nome: 'Rintocco di Ruggine',
                tipo: 'Skill mostro',
                costo: '3 Oculum',
                cooldown: '3 turni',
                descrizione:
                    'La campana rintocca e spacca la guardia. @Danni+${max(14, livello * 2 + grado * 6)} Ruggine, riduce Difesa.',
                danni: max(14, livello * 2 + grado * 6),
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Guardia Campana',
                tipo: 'Skill mostro',
                costo: '2 Materia',
                cooldown: '2 turni',
                descrizione:
                    'Si chiude nella corazza. @Difesa+${max(18, livello + grado * 12)} Ruggine e scudo extra.',
                difesa: max(18, livello + grado * 12),
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Catena Trascinante',
                tipo: 'Skill mostro',
                costo: '1 azione',
                cooldown: '4 turni',
                descrizione:
                    'Trascina un bersaglio vicino. Se cade prende Fragilita e perde movimento.',
                equipaggiata: true,
              ),
            ]);
        } else if (kind == 'Kitty Slime') {
          skills
            ..clear()
            ..addAll([
              CharacterSkill(
                nome: 'Rimbalzo Morbido',
                tipo: 'Skill mostro innocua',
                costo: '1 azione',
                cooldown: '2 turni',
                descrizione:
                    'Rimbalza senza voler ferire. @Danni+${max(1, livello ~/ 2)} Slime solo se provocato.',
                danni: max(1, livello ~/ 2),
                equipaggiata: true,
              ),
              CharacterSkill(
                nome: 'Fusa Gelatinose',
                tipo: 'Skill mostro innocua',
                costo: '1 azione',
                cooldown: '4 turni',
                descrizione:
                    'Se trattato bene cura leggermente un alleato o dona uno scudo morbido.',
                equipaggiata: true,
              ),
            ]);
        }

        if (isFolliaGhostText('$description $nome $kind')) {
          skills
            ..clear()
            ..addAll(
              generatedFolliaMonsterSkills(
                kind: kind,
                level: livello,
                grade: grado,
              ),
            );
          notePersonaggioController.text =
              '${notePersonaggioController.text}\nRegola Follia: piu Follia nel party aumenta la frequenza di questi incontri. Illness Art raddoppia la Follia presa, ma evita il danno passivo. Danno Follia convertibile ora: ${folliaDannoConvertibile()} parziale / ${folliaDannoConvertibile(totale: true)} totale.';
          buffMalusRapidiController.text = [
            buffMalusRapidiController.text,
            '@Danni+16 Psichico',
            '@Difesa+${max(1, livello + grado * 6)} Necrotico',
            '@Stats+5',
          ].where((value) => value.trim().isNotEmpty).join(' ');
        }

        final loadout = matchedMonster == null
            ? null
            : oculumMonsterBookLoadout(
                matchedMonster,
                random: monsterLoadoutRandom ?? Random(),
                level: livello,
                grade: grado,
              );
        final generatedArt = matchedMonster != null
            ? loadout?.art
            : humanoidChoice != null && artMode != 'none'
            ? oculumBalancedHumanoidArt(
                mode: artMode,
                role: humanoidChoice.role,
                element: elements.first,
              )
            : generatedEntityArt(
                mode: artMode,
                elements: elements,
                level: livello,
                grade: grado,
                kind: kind,
              );
        if (matchedMonster != null) {
          final knownTitleKeys = titoli
              .map((title) => title.chiaveSistema)
              .toSet();
          titoli.addAll(
            oculumMonsterBookTitles(
              matchedMonster,
            ).where((title) => knownTitleKeys.add(title.chiaveSistema)),
          );
          skills
            ..clear()
            ..addAll(loadout!.skills);
          arti.clear();
          if (matchedMonster.id == 'cavaliere_morto' &&
              oculumDeadKnightGetsOldLove()) {
            skills.add(
              CharacterSkill(
                nome: 'Un vecchio amore',
                tipo: 'Evocazione mostro',
                costo: '1 azione',
                cooldown: '1 volta per scontro',
                descrizione:
                    'Richiama una donna scheletrica: capelli di un colore casuale (può essere viola), armatura di pelle e arco; si erge dal terreno al livello del Cavaliere Morto. Evoca un vecchio amore. È una Summon del Cavaliere: EXP massima pari a 2 × (5 + Grado), una sola riserva per il party; il Cavaliere che la evoca non riceve EXP, salvo che il Fato la renda realmente ostile.',
                equipaggiata: true,
              ),
            );
          }
        }
        if (generatedArt != null) {
          if (matchedMonster == null &&
              selectedType.toLowerCase().contains('mostro')) {
            oculumCompleteMonsterOpen(
              generatedArt,
              name: kind,
              level: livello,
              grade: grado,
            );
          }
          arti
            ..clear()
            ..add(generatedArt)
            ..addAll(
              matchedMonster == null
                  ? const <CharacterArt>[]
                  : oculumMonsterBookAdditionalArts(matchedMonster),
            );
        } else if (skills.isEmpty && matchedMonster == null) {
          skills.add(
            generatedEntitySkill(
              name: nome,
              element: elements.first,
              level: livello,
              grade: grado,
              index: 1,
            ),
          );
        }

        if (matchedMonster != null &&
            monsterBookUsableSkillIds(matchedMonster).isEmpty) {
          skills.clear();
          arti.clear();
        } else if (loadout?.weakOpen case final weakOpen?) {
          arti.add(weakOpen);
        }
        if (selectedType.toLowerCase().contains('mostro') ||
            matchedMonster != null) {
          final hasSkills =
              skills.isNotEmpty ||
              (matchedMonster?.skillIds.isNotEmpty ?? false) ||
              arti.any(oculumArtHasUsableSkills);
          final hasArt =
              matchedMonster != null &&
                  matchedMonster.encounterRules['loadoutPolicy'] ==
                      'sample_three'
              ? oculumMonsterHasOculumArt(matchedMonster)
              : arti.any(
                  (art) =>
                      const [
                        'oculum',
                        'oculum art',
                        'art mostro',
                      ].contains(art.tipo.toLowerCase()) &&
                      oculumArtHasUsableSkills(art),
                );
          final allocatedBase =
              statsMostroForzate ??
              (matchedMonster != null
                  ? oculumMonsterCreationStats(matchedMonster, livello)
                  : oculumDistributeMonsterStats(
                      monsterPointBudget,
                      hasSkills: hasSkills,
                      hasOculumArt: hasArt,
                      role: '$kind $description',
                    ));
          final allocated = randomizzaPuntiMostro
              ? oculumVaryMonsterStats(allocatedBase, hasOculumArt: hasArt)
              : allocatedBase;
          final total = allocated.values.fold<int>(
            0,
            (sum, value) => sum + max(0, value),
          );
          final requiresOculum = hasArt;
          final corrected =
              ((requiresOculum && (allocated['oculum'] ?? 0) <= 0) ||
                  (!requiresOculum && (allocated['oculum'] ?? 0) > 0))
              ? oculumDistributeMonsterStats(
                  max(requiresOculum ? 4 : 3, total),
                  hasSkills: hasSkills,
                  hasOculumArt: hasArt,
                  role: kind,
                )
              : allocated;
          int assigned(String key) =>
              max(0, ((corrected[key] ?? 0) * variantMultiplier).round());
          resilienzaController.text = '${assigned('resilienza')}';
          volontaController.text = '${assigned('volonta')}';
          materiaController.text = '${assigned('materia')}';
          oculumController.text = '${assigned('oculum')}';
          currentResilienzaController.text = resilienzaController.text;
          currentVolontaController.text = volontaController.text;
          currentMateriaController.text = materiaController.text;
          applyTemporaryOculumState(
            TemporaryOculumState(
              normalCurrent: assigned('oculum'),
              temporary: 0,
              rollsRemaining: 0,
            ),
          );
          monsterStatPoints = 0;
        }

        if (enemyProfile) {
          for (final skill in skills) {
            skill.equipaggiata = false;
          }
          for (final art in arti) {
            art.sbloccata = false;
          }
        }

        if (matchedMonster == null && selectedType.toLowerCase() == 'npc') {
          skills
            ..clear()
            ..addAll(
              quickNpcSkills.values.map(
                (skill) =>
                    CharacterSkill.fromJson(skill.toJson())
                      ..equipaggiata = true,
              ),
            );
        }
        currentResilienzaController.text = resilienzaController.text;
        currentVolontaController.text = volontaController.text;
        currentMateriaController.text = materiaController.text;
        applyTemporaryOculumState(
          TemporaryOculumState(
            normalCurrent: oculumBase(),
            temporary: 0,
            rollsRemaining: 0,
          ),
        );
        if (matchedMonster != null) {
          final id = matchedMonster.id;
          if (id.startsWith('uomo_maschera') || id == 'ombra_ignota') {
            nomeController.text = nextGeneratedSheetName(matchedMonster.nameIt);
            for (final stat in hiddenEyeStats) {
              if (id == 'uomo_maschera_blu' &&
                      const {'riflessi', 'precisione'}.contains(stat.id) ||
                  id == 'uomo_maschera_rossa' && stat.id == 'schianto' ||
                  id == 'ombra_ignota' &&
                      const {'riflessi', 'sussurri'}.contains(stat.id)) {
                stat.valore += 6;
              }
            }
            ensureMaskedPassives();
          }
          if (id == 'nuvi' || id == 'pupazzo_artigliato') {
            final colors = id == 'nuvi'
                ? const ['Avorio', 'Lavanda', 'Pesca', 'Celeste', 'Menta']
                : const ['Ardesia', 'Prugna', 'Muschio', 'Blu notte'];
            final color = colors[Random.secure().nextInt(colors.length)];
            planarState['creatureColor'] = color;
            nomeController.text = '${matchedMonster.nameIt} $color';
          }
          if (id == 'coniglio_prestigiatore') {
            final colors = [
              'fuoco',
              'acqua',
              'gelo',
              'vento',
              'fulmine',
              'luce',
              'buio',
            ]..shuffle(Random.secure());
            planarState['rabbitElements'] = colors.take(3).toList();
            final template = monsterBookConcreteTechnique(
              'rabbit_elemental_trick',
            );
            final original = skills
                .where((s) => s.nome == 'Trucco elementale')
                .firstOrNull;
            if (original != null && template != null) {
              skills.remove(original);
              for (final element in colors.take(3)) {
                final copy = CharacterSkill.fromJson(original.toJson());
                copy.nome = 'Trucco di ${elementDisplayName(element)}';
                for (final form in copy.forme) {
                  for (final effect in form.effettiStrutturati.where(
                    (e) => e.type == 'danno',
                  )) {
                    effect.elementType = element;
                  }
                }
                skills.add(copy);
              }
            }
            for (final art in arti) {
              final trick = art.skills
                  .where((s) => s.nome == 'Trucco elementale')
                  .firstOrNull;
              if (trick != null) {
                art.skills.remove(trick);
                for (final element in colors.take(3)) {
                  final copy = ArtSkill.fromJson(trick.toJson());
                  copy.nome = 'Trucco di ${elementDisplayName(element)}';
                  for (var f = 0; f < 3; f++) {
                    for (final effect
                        in copy
                            .effettiEvoluzione(f + 1)
                            .where((e) => e.type == 'danno')) {
                      effect.elementType = element;
                    }
                  }
                  art.skills.add(copy);
                }
              }
            }
          }
          if (id == 'coniglio_plasma') {
            inventario.add(
              InventoryItem(
                nome: 'Catene runiche d’intrappolamento',
                peso: 1.2,
                quantita: 1,
                livelloOggetto: livello,
                note:
                    'Oggetto di Postea: immobilizza fino alla liberazione con Forza o Riflessi contro il tiro originale. Costo Materia e CD modificabili.',
                ability: oculumEquipmentAbilityFromArt(
                  oculumMonsterBookArt(matchedMonster).skills.firstWhere(
                    (s) => s.nome == 'Catene d’intrappolamento',
                  ),
                ),
              ),
            );
          }
          if (id == 'observers_tear' || id == 'obser_sunshine') {
            final solar = id == 'obser_sunshine';
            oculumController.text = solar ? '0' : '6';
            applyTemporaryOculumState(
              TemporaryOculumState(
                normalCurrent: solar ? 0 : 6,
                temporary: 0,
                rollsRemaining: 0,
              ),
            );
            obserController.text =
                '${solar ? 20 + Random.secure().nextInt(81) : 80 + Random.secure().nextInt(121)}';
            final manifestation = hiddenEyeStats
                .where((s) => s.id == 'manifestazione_potere')
                .firstOrNull;
            if (manifestation != null) manifestation.valore = solar ? 10 : 18;
            planarState['oculumColor'] = solar ? 'oro' : 'viola';
          }
          if (id == 'saltalungo_maculato') {
            final reflex = hiddenEyeStats
                .where((s) => s.id == 'riflessi')
                .firstOrNull;
            if (reflex != null) reflex.valore += 6;
          }
          if (id == 'famelico_oblio') {
            for (final stat in hiddenEyeStats.where(
              (s) => s.id == 'riflessi' || s.id == 'forza',
            )) {
              stat.valore = 6;
            }
          }
        }
        currentHpController.text = maxHp().toString();
        // Una scheda mostro nasce pronta allo scontro: come per una nuova
        // scheda personaggio, le risorse correnti coincidono con i massimali.
        // Non muta i valori del Book e non tocca schede già salvate.
        if (enemyProfile) {
          for (final art in arti) {
            if (art.hasIntegrity) {
              art.integritaCorrente = artIntegrityEffectiveMaximum(art);
            }
          }
          scudoOculumController.text = scudoOculumMax().toString();
        }
        final countedMembers = max(1, generatedStats['countedMembers'] ?? 1);
        final enemyShieldBonus = enemyProfile ? livello * countedMembers : 0;
        scudoController.text = max(
          leggiNumero(scudoController),
          scudoRefullTarget() + enemyShieldBonus,
        ).toString();
        if (kind == 'Serafino') {
          scudoCriticoController.text = '2';
          scudoOculumMaxController.text = '${livello * 5}';
          scudoOculumController.text = '${livello * 5}';
        }
        final profile = generatedStats['profile'] ?? 0;
        final profileLabel = profile > 0
            ? t('buff positivo raro', 'rare positive buff')
            : profile < 0
            ? t('malus raro', 'rare negative malus')
            : t('media party', 'party average');
        if (profile > 0) {
          final bonus = max(2, livello + grado * 3);
          buffMalusRapidiController.text = [
            buffMalusRapidiController.text,
            '@Danni+$bonus ${elementDisplayName(elements.first)}',
            '@Difesa+$bonus ${elementDisplayName(defenseElement)}',
          ].where((value) => value.trim().isNotEmpty).join(' ');
        } else if (profile < 0) {
          buffMalusRapidiController.text = [
            buffMalusRapidiController.text,
            '@Danni-1 ${elementDisplayName(elements.first)}',
          ].where((value) => value.trim().isNotEmpty).join(' ');
        }
        if (enemyProfile) {
          final roleTraits = generatedMonsterRoleTraits(
            description: description,
            name: nome,
            profile: profile,
            monsterBookSpawn: matchedMonster != null,
          );
          if (roleTraits.isNotEmpty) {
            buffMalusRapidiController.text = [
              buffMalusRapidiController.text,
              ...roleTraits,
            ].where((value) => value.trim().isNotEmpty).join(' ');
          }
        }
        if (humanoidChoice != null) {
          final roleBudget = [
            'resilienza',
            'volonta',
            'materia',
            'oculum',
          ].fold<int>(0, (sum, key) => sum + (generatedStats[key] ?? 0));
          applyHumanoidRole(
            humanoidChoice,
            roleBudget,
            livello,
            grado,
            elementDisplayName(elements.first),
          );
          currentHpController.text = maxHp().toString();
        }
        if (outfit != null) {
          _giveRiteOutfit(outfit);
          currentHpController.text = maxHp().toString();
        }
        oculusModData['entityKind'] =
            selectedType.toLowerCase().contains('mostro')
            ? 'monster'
            : selectedType.toLowerCase().contains('npc')
            ? 'npc'
            : 'player';
        oculusModData['monsterRank'] =
            statGenerationType.toLowerCase().contains('mini')
            ? 'miniBoss'
            : statGenerationType.toLowerCase().contains('boss')
            ? 'boss'
            : 'normal';
        if (createWithOculusRules) {
          activeGameMod = 'oculus';
          oculusModData['name'] = nome;
          oculusModData['level'] = livello.clamp(0, 12);
          oculusAwardGrowth(oculusModData, livello);
        }
        risultato = t(
          'Scheda rapida $nome creata: $selectedType, $kind, $profileLabel (${campaignDifficultyLabel()}).',
          'Quick sheet $nome created: $selectedType, $kind, $profileLabel (${campaignDifficultyLabel()}).',
        );
        aggiungiLog(risultato);
      });

      restoreMonsterAppearance(
        schedePersonaggio[schedaCorrente],
        newlyCreated: true,
      );
      if (matchedMonster?.id == 'deadly_sins') {
        inventario.add(
          oculumDeadlySinsWeapon(
            matchedMonster!,
            livello,
            grado,
            'initial:${sheetTagAt(schedaCorrente)}',
          )..equipaggiata = true,
        );
      }
      if (matchedMonster?.id == 'teschio_monaco') {
        schivateOculumBonus = max(0, 2 - schivataOculumBase());
      }
      if (matchedMonster?.id == 'manichino_baghest') {
        initializeBaghestPuppet();
      }
      salvaSchedaCorrenteInMemoria();
      if (isMeccanioBookId(
        '${schedePersonaggio[schedaCorrente]['monsterBookSourceId'] ?? ''}',
      )) {
        configureMeccanio(schedaCorrente);
        salvaSchedaCorrenteInMemoria();
      }
      if (fightCreatorScope != null && sheetSideAt(schedaCorrente) == 'enemy') {
        final maximum = maxHp();
        final health = oculumFightCreatorInitialHealth(
          maximum,
          random: fightCreatorWoundRandom ?? Random.secure(),
        );
        setState(() {
          currentHpController.text = '${health.hp}';
          schedePersonaggio[schedaCorrente]['fightCreatorInitialHealth'] = {
            'remainingHpPercent': health.percent,
            'initialHp': health.hp,
            'maximumHpAtCreation': maximum,
          };
        });
        salvaSchedaCorrenteInMemoria();
      }
      createdNames.add(nome);
      if (monsterBookSource?.id.startsWith('pawn_guardiano') ?? false) {
        registerPawnCreature(pawnCreatureOwner);
      }
      if (quickSheetAddToInitiative && enemyProfile) {
        addSheetToMasterInitiative(schedaCorrente, rollInitiative: true);
      }
    }

    setState(() {
      risultato = t(
        'Generate ${createdNames.length} schede: ${createdNames.join(', ')}.',
        'Generated ${createdNames.length} sheets: ${createdNames.join(', ')}.',
      );
      aggiungiLog(risultato);
    });

    await salvaDati();
  }

  void cambiaTipoScheda(String tipo) {
    if (!tipiScheda.contains(tipo)) return;

    setState(() {
      tipoSchedaController.text = tipo;

      if (tipo == 'Mostro' && monsterStatPoints == 0) {
        monsterStatPoints = leggiNumero(livelloController) * 9;
      }

      risultato = t(
        'Tipo scheda cambiato in: $tipo.',
        'Sheet type changed to: $tipo.',
      );

      aggiungiLog('Tipo scheda cambiato in: $tipo.');
    });

    programmaSalvataggio();
  }

  // =====================================================
  // IMMAGINE PERSONAGGIO
  // =====================================================

  Future<void> scegliImmagine() async {
    final origin = currentSheetScrollId();
    final campaign = activeCampaignId;
    final XFile? file = await _picker.pickImage(source: ImageSource.gallery);

    if (file == null) return;

    final bytes = await file.readAsBytes();
    if (!_portraitEditIsCurrent(origin, campaign)) return;
    await importaImmaginePersonaggioDaBytes(
      bytes,
      sourceName: file.name.trim().isEmpty ? 'gallery' : file.name.trim(),
    );
  }

  Future<void> incollaImmaginePersonaggioDaClipboard() async {
    final origin = currentSheetScrollId();
    final campaign = activeCampaignId;
    try {
      final clipboardImage = await Pasteboard.image;
      if (!_portraitEditIsCurrent(origin, campaign)) return;
      if (clipboardImage != null && clipboardImage.isNotEmpty) {
        await importaImmaginePersonaggioDaBytes(
          clipboardImage,
          sourceName: t('appunti', 'clipboard'),
        );
        return;
      }

      if (!kIsWeb) {
        final files = await Pasteboard.files();
        for (final rawPath in files) {
          final path = rawPath.startsWith('file:')
              ? Uri.parse(rawPath).toFilePath()
              : rawPath;
          final file = File(path);
          if (!await file.exists()) continue;

          final bytes = await file.readAsBytes();
          if (!_portraitEditIsCurrent(origin, campaign)) return;
          if (!oculumIsPortraitGif(bytes) && img.decodeImage(bytes) == null) {
            continue;
          }

          await importaImmaginePersonaggioDaBytes(
            bytes,
            sourceName: file.uri.pathSegments.isEmpty
                ? t('appunti', 'clipboard')
                : Uri.decodeComponent(file.uri.pathSegments.last),
          );
          return;
        }
      }

      if (!_portraitEditIsCurrent(origin, campaign)) return;
      setState(() {
        risultato = t(
          'Nessuna immagine trovata negli appunti.',
          'No image found in the clipboard.',
        );
        aggiungiLog(risultato);
      });
    } catch (error) {
      if (!_portraitEditIsCurrent(origin, campaign)) return;
      setState(() {
        risultato = t(
          'Impossibile leggere l\'immagine dagli appunti.',
          'Could not read an image from the clipboard.',
        );
        aggiungiLog('$risultato ($error)');
      });
    }
  }

  Future<void> copiaImmaginePersonaggioNegliAppunti() async {
    final bytes = immaginePersonaggio;
    if (bytes == null || bytes.isEmpty) return;

    try {
      await Pasteboard.writeImage(bytes);
      if (!mounted) return;
      setState(() {
        risultato = t(
          'Immagine personaggio copiata negli appunti.',
          'Character image copied to the clipboard.',
        );
        aggiungiLog(risultato);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        risultato = t(
          'Impossibile copiare l\'immagine negli appunti.',
          'Could not copy the image to the clipboard.',
        );
        aggiungiLog('$risultato ($error)');
      });
    }
  }

  Future<void> scaricaImmaginePersonaggio() async {
    final bytes = immaginePersonaggio;
    if (bytes == null || bytes.isEmpty) return;
    await _scaricaImmaginePersonaggioBytes(bytes);
  }

  Future<void> _scaricaImmaginePersonaggioBytes(Uint8List bytes) async {
    try {
      final now = DateTime.now();
      final stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_'
          '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}'
          '${now.second.toString().padLeft(2, '0')}';
      final rawName = nomeController.text.trim();
      final safeName = rawName
          .replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_')
          .replaceAll(RegExp(r'_+'), '_')
          .replaceAll(RegExp(r'^_|_$'), '');
      final type = oculumPortraitFileType(bytes);
      final fileName =
          'oculum_${safeName.isEmpty ? 'personaggio' : safeName}_$stamp.${type.extension}';

      if (kIsWeb) {
        await oculumDownloadBytes(
          bytes: bytes,
          fileName: fileName,
          mimeType: type.mimeType,
        );
        if (!mounted) return;
        setState(() {
          risultato = t(
            'Download immagine avviato.',
            'Image download started.',
          );
          aggiungiLog(risultato);
        });
        return;
      }

      Directory directory;
      try {
        directory =
            await getDownloadsDirectory() ??
            await getApplicationDocumentsDirectory();
      } catch (_) {
        directory = await getApplicationDocumentsDirectory();
      }
      final oculumDirectory = Directory(
        '${directory.path}${Platform.pathSeparator}Oculum',
      );
      if (!await oculumDirectory.exists()) {
        await oculumDirectory.create(recursive: true);
      }
      final file = File(
        '${oculumDirectory.path}${Platform.pathSeparator}$fileName',
      );
      await file.writeAsBytes(bytes, flush: true);

      if (!mounted) return;
      setState(() {
        risultato = t(
          'Immagine salvata: ${file.path}',
          'Image saved: ${file.path}',
        );
        aggiungiLog(risultato);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        risultato = t(
          'Impossibile salvare l\'immagine.',
          'Could not save the image.',
        );
        aggiungiLog('$risultato ($error)');
      });
    }
  }

  void mostraAzioniImmaginePersonaggio() {
    if (immaginePersonaggio == null || !mounted) return;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF111111),
      builder: (sheetContext) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.animation, color: Colors.white),
              title: Text(
                t('Crea GIF ritratto', 'Create portrait GIF'),
                style: const TextStyle(color: Colors.white),
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                unawaited(_creaGifRitratto());
              },
            ),
            ListTile(
              leading: const Icon(Icons.copy, color: Colors.white),
              title: Text(
                t('Copia negli appunti', 'Copy to clipboard'),
                style: const TextStyle(color: Colors.white),
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                unawaited(copiaImmaginePersonaggioNegliAppunti());
              },
            ),
            ListTile(
              leading: const Icon(Icons.download, color: Colors.white),
              title: Text(
                t('Scarica immagine', 'Download image'),
                style: const TextStyle(color: Colors.white),
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                unawaited(scaricaImmaginePersonaggio());
              },
            ),
          ],
        ),
      ),
    );
  }

  bool _portraitEditIsCurrent(String origin, String campaign) =>
      mounted &&
      currentSheetScrollId() == origin &&
      activeCampaignId == campaign;

  void _portraitImportMessage(String message) {
    if (!mounted) return;
    setState(() {
      risultato = message;
      aggiungiLog(message);
    });
  }

  Future<void> _creaGifRitratto() async {
    final origin = currentSheetScrollId();
    final campaign = activeCampaignId;
    final current = immaginePersonaggio;
    final pickFile = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(t('Immagine di partenza', 'Source image')),
        children: [
          if (current != null)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(t('Ritratto attuale', 'Current portrait')),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(t('Scegli un’immagine', 'Choose an image')),
          ),
        ],
      ),
    );
    if (pickFile == null || !_portraitEditIsCurrent(origin, campaign)) return;

    Uint8List? source = current;
    ({Uint8List bytes, int width, int height})? preview;
    try {
      if (pickFile) {
        final file = await _picker.pickImage(source: ImageSource.gallery);
        if (file == null) return;
        source = await file.readAsBytes();
      }
      if (source == null || !_portraitEditIsCurrent(origin, campaign)) return;
      preview = kIsWeb
          ? oculumPortraitGifPreview(source)
          : await compute(oculumPortraitGifPreview, source);
    } catch (_) {
      preview = null;
    }
    if (!mounted || !_portraitEditIsCurrent(origin, campaign)) return;
    if (source == null || preview == null) {
      _portraitImportMessage(
        t('Immagine di partenza non valida.', 'Invalid source image.'),
      );
      return;
    }
    final sourceBytes = source;
    final previewData = preview;
    final result = await showDialog<OculumPortraitGifResult>(
      context: context,
      builder: (_) => OculumPortraitGifEditor(
        source: sourceBytes,
        preview: previewData,
        english: linguaInglese,
      ),
    );
    if (result == null || !_portraitEditIsCurrent(origin, campaign)) return;
    if (result.apply) {
      await _salvaImmaginePersonaggio(result.bytes);
    } else {
      await _scaricaImmaginePersonaggioBytes(result.bytes);
    }
  }

  Future<void> importaImmaginePersonaggioDaBytes(
    Uint8List bytes, {
    String sourceName = '',
  }) async {
    final origin = currentSheetScrollId();
    final campaign = activeCampaignId;
    if (bytes.isEmpty) {
      _portraitImportMessage(
        t('Immagine vuota ignorata.', 'Empty image ignored.'),
      );
      return;
    }

    if (oculumIsPortraitGif(bytes)) {
      final valid = kIsWeb
          ? oculumCanImportPortraitGif(bytes)
          : await compute(oculumCanImportPortraitGif, bytes);
      if (!_portraitEditIsCurrent(origin, campaign)) return;
      if (!valid) {
        _portraitImportMessage(
          t(
            'GIF non valida o troppo grande. Massimo 384 KiB, 1024 px per lato e 120 fotogrammi entro il limite di decodifica.',
            'Invalid or oversized GIF. Up to 384 KiB, 1024 px per side and 120 frames within the decoding budget.',
          ),
        );
        return;
      }
      await _salvaImmaginePersonaggio(bytes, sourceName: sourceName);
      return;
    }

    final cropped = await mostraEditorCropEsagono(bytes);
    if (!_portraitEditIsCurrent(origin, campaign)) return;
    if (cropped == null || cropped.isEmpty) {
      _portraitImportMessage(
        t(
          'Ritaglio annullato: immagine precedente mantenuta.',
          'Crop cancelled: previous image kept.',
        ),
      );
      return;
    }

    await _salvaImmaginePersonaggio(cropped, sourceName: sourceName);
  }

  Future<void> _salvaImmaginePersonaggio(
    Uint8List bytes, {
    String sourceName = '',
  }) async {
    setState(() {
      immaginePersonaggio = bytes;
      if (schedaCorrente >= 0 && schedaCorrente < schedePersonaggio.length) {
        schedePersonaggio[schedaCorrente]['immaginePersonaggioBase64'] =
            base64Encode(bytes);
      }
      final suffix = sourceName.trim().isEmpty ? '' : ' ($sourceName)';
      risultato = t(
        'Immagine scheda aggiornata$suffix.',
        'Sheet image updated$suffix.',
      );
      aggiungiLog(risultato);
    });

    await salvaDati();
  }

  Future<Uint8List?> mostraEditorCropEsagono(Uint8List bytes) async {
    final previewInput = <String, dynamic>{'bytes': bytes, 'maxDimension': 512};
    final previewData = kIsWeb
        ? oculumPreparePortraitEditorPreview(previewInput)
        : await compute(
            oculumPreparePortraitEditorPreview,
            previewInput,
            debugLabel: 'oculum-portrait-editor-preview',
          );
    final previewRaw = previewData['bytes'];
    final decoded = previewRaw is Uint8List
        ? img.decodeImage(previewRaw)
        : null;
    if (decoded == null || decoded.width <= 0 || decoded.height <= 0) {
      if (!mounted) return null;
      setState(() {
        risultato = t('Immagine non leggibile.', 'Image could not be read.');
        aggiungiLog(risultato);
      });
      return null;
    }
    if (!mounted) return null;

    double zoom = 1.0;
    double offsetX = 0.0;
    double offsetY = 0.0;
    int rotationDegrees = 0;
    bool flipHorizontal = false;
    double contrast = 1.0;
    double saturation = 1.0;
    double brightness = 1.0;
    int outputSize = 0;
    int outputQuality = 96;
    bool renderingFinal = false;
    String workingCacheKey = '';
    img.Image? workingCache;
    String previewCacheKey = '';
    Uint8List previewCache = Uint8List(0);

    return showDialog<Uint8List>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final compact = MediaQuery.of(context).size.shortestSide < 600;
            final previewSize = compact ? 230.0 : 340.0;
            img.Image editedImage() {
              final cacheKey =
                  '$rotationDegrees:$flipHorizontal:'
                  '${contrast.toStringAsFixed(3)}:'
                  '${saturation.toStringAsFixed(3)}:'
                  '${brightness.toStringAsFixed(3)}';
              if (workingCache != null && workingCacheKey == cacheKey) {
                return workingCache!;
              }
              var result = img.Image.from(decoded);
              if (rotationDegrees % 360 != 0) {
                result = img.copyRotate(
                  result,
                  angle: rotationDegrees,
                  interpolation: img.Interpolation.linear,
                );
              }
              if (flipHorizontal) {
                result = img.flipHorizontal(result);
              }
              if (contrast != 1.0 || saturation != 1.0 || brightness != 1.0) {
                result = img.adjustColor(
                  result,
                  contrast: contrast,
                  saturation: saturation,
                  brightness: brightness,
                );
              }
              workingCacheKey = cacheKey;
              workingCache = result;
              return result;
            }

            final working = editedImage();

            Rect cropRect() {
              final minSide = min(working.width, working.height);
              final cropSide = (minSide / zoom).round().clamp(1, minSide);
              final maxX = max(0, working.width - cropSide);
              final maxY = max(0, working.height - cropSide);
              final cropX = ((offsetX + 1) * 0.5 * maxX).round().clamp(0, maxX);
              final cropY = ((offsetY + 1) * 0.5 * maxY).round().clamp(0, maxY);
              return Rect.fromLTWH(
                cropX.toDouble(),
                cropY.toDouble(),
                cropSide.toDouble(),
                cropSide.toDouble(),
              );
            }

            Uint8List cropPreviewImage() {
              final cacheKey =
                  '$workingCacheKey:${zoom.toStringAsFixed(3)}:'
                  '${offsetX.toStringAsFixed(3)}:'
                  '${offsetY.toStringAsFixed(3)}:$compact';
              if (previewCacheKey == cacheKey && previewCache.isNotEmpty) {
                return previewCache;
              }
              final rect = cropRect();
              final cropped = img.copyCrop(
                working,
                x: rect.left.round(),
                y: rect.top.round(),
                width: rect.width.round(),
                height: rect.height.round(),
              );
              final targetSize = compact ? 230 : 340;
              final resized = img.copyResize(
                cropped,
                width: targetSize,
                height: targetSize,
                interpolation: img.Interpolation.linear,
              );
              final encoded = resized.hasAlpha
                  ? img.encodePng(resized)
                  : img.encodeJpg(resized, quality: 72);
              if (encoded.isEmpty) return Uint8List(0);
              previewCacheKey = cacheKey;
              previewCache = Uint8List.fromList(encoded);
              return previewCache;
            }

            void clampOffsets() {
              final rect = cropRect();
              if (working.width <= rect.width.round()) offsetX = 0.0;
              if (working.height <= rect.height.round()) offsetY = 0.0;
              offsetX = offsetX.clamp(-1.0, 1.0).toDouble();
              offsetY = offsetY.clamp(-1.0, 1.0).toDouble();
            }

            void moveCrop(Offset delta) {
              setDialogState(() {
                final rect = cropRect();
                final horizontalRoom = max(0.0, working.width - rect.width);
                final verticalRoom = max(0.0, working.height - rect.height);
                if (horizontalRoom > 0) {
                  offsetX = (offsetX + delta.dx / previewSize * 2.0)
                      .clamp(-1.0, 1.0)
                      .toDouble();
                }
                if (verticalRoom > 0) {
                  offsetY = (offsetY + delta.dy / previewSize * 2.0)
                      .clamp(-1.0, 1.0)
                      .toDouble();
                }
              });
            }

            final previewBytes = cropPreviewImage();

            Widget slider({
              required String label,
              required double value,
              required double min,
              required double max,
              required ValueChanged<double> onChanged,
            }) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: primaryColor,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Slider(
                    value: value,
                    min: min,
                    max: max,
                    activeColor: tertiaryColor,
                    inactiveColor: primaryColor.withValues(alpha: 0.22),
                    onChanged: (next) => setDialogState(() => onChanged(next)),
                  ),
                ],
              );
            }

            return Dialog(
              backgroundColor: const Color(0xFF060408),
              insetPadding: EdgeInsets.all(compact ? 10 : 18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: tertiaryColor.withValues(alpha: 0.75)),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: SingleChildScrollView(
                  child: Padding(
                    padding: EdgeInsets.all(compact ? 12 : 18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.crop, color: tertiaryColor),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                t(
                                  'Ritaglia immagine esagonale',
                                  'Crop hex portrait',
                                ),
                                style: TextStyle(
                                  color: tertiaryColor,
                                  fontSize: compact ? 17 : 21,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.pop(dialogContext),
                              icon: Icon(Icons.close, color: primaryColor),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Center(
                          child: SizedBox(
                            width: previewSize,
                            height: previewSize,
                            child: GestureDetector(
                              onPanUpdate: (details) => moveCrop(details.delta),
                              child: ClipPath(
                                clipper: const HexagonClipper(),
                                child: ColoredBox(
                                  color: backgroundTopColor,
                                  child: previewBytes.isEmpty
                                      ? Image.memory(
                                          bytes,
                                          fit: BoxFit.cover,
                                          alignment: Alignment(
                                            offsetX,
                                            offsetY,
                                          ),
                                        )
                                      : Image.memory(
                                          previewBytes,
                                          fit: BoxFit.cover,
                                          gaplessPlayback: true,
                                        ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: smallInfoText(
                            t(
                              'Trascina l\'immagine o usa gli slider. Il ritaglio salvato e esattamente quello mostrato.',
                              'Drag the image or use the sliders. The saved crop is exactly what is shown.',
                            ),
                            color: primaryColor.withValues(alpha: 0.72),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () {
                                setDialogState(() {
                                  rotationDegrees =
                                      (rotationDegrees + 90) % 360;
                                  offsetX = 0.0;
                                  offsetY = 0.0;
                                });
                              },
                              icon: const Icon(Icons.rotate_90_degrees_cw),
                              label: Text(t('Ruota', 'Rotate')),
                            ),
                            OutlinedButton.icon(
                              onPressed: () {
                                setDialogState(() {
                                  flipHorizontal = !flipHorizontal;
                                  offsetX = 0.0;
                                });
                              },
                              icon: const Icon(Icons.flip),
                              label: Text(t('Specchia', 'Flip')),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        slider(
                          label: t('Zoom', 'Zoom'),
                          value: zoom,
                          min: 1.0,
                          max: 3.0,
                          onChanged: (next) {
                            zoom = next;
                            clampOffsets();
                          },
                        ),
                        slider(
                          label: t('Sposta orizzontale', 'Move horizontal'),
                          value: offsetX,
                          min: -1.0,
                          max: 1.0,
                          onChanged: (next) {
                            offsetX = next;
                            clampOffsets();
                          },
                        ),
                        slider(
                          label: t('Sposta verticale', 'Move vertical'),
                          value: offsetY,
                          min: -1.0,
                          max: 1.0,
                          onChanged: (next) {
                            offsetY = next;
                            clampOffsets();
                          },
                        ),
                        slider(
                          label: t('Contrasto', 'Contrast'),
                          value: contrast,
                          min: 0.65,
                          max: 1.45,
                          onChanged: (next) => contrast = next,
                        ),
                        slider(
                          label: t('Saturazione', 'Saturation'),
                          value: saturation,
                          min: 0.55,
                          max: 1.55,
                          onChanged: (next) => saturation = next,
                        ),
                        slider(
                          label: t('Luminosita', 'Brightness'),
                          value: brightness,
                          min: 0.75,
                          max: 1.35,
                          onChanged: (next) => brightness = next,
                        ),
                        slider(
                          label: t('Qualita salvataggio', 'Save quality'),
                          value: outputQuality.toDouble(),
                          min: 72,
                          max: 96,
                          onChanged: (next) => outputQuality = next.round(),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  setDialogState(() {
                                    zoom = 1.0;
                                    offsetX = 0.0;
                                    offsetY = 0.0;
                                    rotationDegrees = 0;
                                    flipHorizontal = false;
                                    contrast = 1.0;
                                    saturation = 1.0;
                                    brightness = 1.0;
                                    outputSize = 0;
                                    outputQuality = 96;
                                  });
                                },
                                icon: const Icon(Icons.restart_alt),
                                label: Text(t('Reset', 'Reset')),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: renderingFinal
                                    ? null
                                    : () async {
                                        setDialogState(
                                          () => renderingFinal = true,
                                        );
                                        final renderInput = <String, dynamic>{
                                          'bytes': bytes,
                                          'zoom': zoom,
                                          'offsetX': offsetX,
                                          'offsetY': offsetY,
                                          'rotationDegrees': rotationDegrees,
                                          'flipHorizontal': flipHorizontal,
                                          'contrast': contrast,
                                          'saturation': saturation,
                                          'brightness': brightness,
                                          'outputSize': outputSize,
                                          'outputQuality': outputQuality,
                                        };
                                        final cropped = kIsWeb
                                            ? oculumRenderPortraitEditorCrop(
                                                renderInput,
                                              )
                                            : await compute(
                                                oculumRenderPortraitEditorCrop,
                                                renderInput,
                                                debugLabel:
                                                    'oculum-portrait-editor-final',
                                              );
                                        if (!dialogContext.mounted) return;
                                        if (cropped.isEmpty) {
                                          setDialogState(
                                            () => renderingFinal = false,
                                          );
                                          return;
                                        }
                                        Navigator.pop(dialogContext, cropped);
                                      },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: tertiaryColor,
                                  foregroundColor:
                                      tertiaryColor.computeLuminance() > 0.45
                                      ? Colors.black
                                      : Colors.white,
                                ),
                                icon: renderingFinal
                                    ? const SizedBox.square(
                                        dimension: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.check),
                                label: Text(
                                  renderingFinal
                                      ? t('Elaborazione...', 'Processing...')
                                      : t('Usa ritaglio', 'Use crop'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void rimuoviImmagine() {
    setState(() {
      immaginePersonaggio = null;
      aggiungiLog('Immagine scheda rimossa.');
    });

    programmaSalvataggio();
  }

  // =====================================================
}
