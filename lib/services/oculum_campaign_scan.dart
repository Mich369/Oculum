import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'oculum_save_profile.dart';

/// Device-only preferences. Never include a user's folder in a campaign or
/// account payload. A selected file on the web or a phone is a one-shot grant.
class OculumScanPreferences {
  OculumScanPreferences(this._prefs);

  final SharedPreferences _prefs;
  String _key(String name) => oculumProfiledStorageKey('oculum.scan.v1.$name');
  bool get autoRefresh => _prefs.get(_key('refresh')) == true;
  String? get folder {
    final path = _prefs.get(_key('folder'));
    return path is String ? path : null;
  }

  Future<bool> claimOffer() async {
    if (_prefs.get(_key('offered')) == true) return false;
    return _prefs.setBool(_key('offered'), true);
  }

  Future<bool> setRefresh(bool enabled) =>
      _prefs.setBool(_key('refresh'), enabled);

  Future<bool> setFolder(String? folder) => folder == null
      ? _prefs.remove(_key('folder'))
      : _prefs.setString(_key('folder'), folder);
}

typedef OculumBackupSource = ({String name, Future<String?> Function() read});

class OculumFoundCampaign {
  const OculumFoundCampaign(this.source, this.meta);

  final OculumBackupSource source;
  final OculumCampaignInfo meta;

  /// Do not keep a whole campaign with its images in the results list. Read
  /// again on confirmation, rejecting rotated backups and changed files.
  Future<Map<String, dynamic>?> readVerified() async {
    final raw = await source.read();
    if (raw == null) return null;
    return compute(_verifiedCampaign, (raw, meta));
  }
}

typedef OculumCampaignInfo = ({
  String id,
  String title,
  int sheets,
  int timestamp,
  int revision,
  String fingerprint,
});

// Preserve the exact compact JSON fingerprint without retaining both a
// second JSON string and all its UTF-8 bytes for image-heavy campaigns.
class _CampaignDigest implements Sink<List<int>> {
  final digest = SHA256Digest();

  @override
  void add(List<int> chunk) {
    final bytes = chunk is Uint8List ? chunk : Uint8List.fromList(chunk);
    digest.update(bytes, 0, bytes.length);
  }

  @override
  void close() {}
}

String _fingerprint(Map value) {
  final sink = _CampaignDigest();
  JsonUtf8Encoder(null, null, 64 * 1024).startChunkedConversion(sink)
    ..add(value)
    ..close();
  final bytes = Uint8List(sink.digest.digestSize);
  sink.digest.doFinal(bytes, 0);
  return base64Url.encode(bytes);
}

// Only legacy saves without IDs need canonical ordering. Modern campaigns
// keep their exact structure and avoid sorting every sheet at scan time.
Object? _legacyContent(Object? value) {
  if (value is List) return value.map(_legacyContent).toList(growable: false);
  if (value is Map<String, dynamic>) {
    return <String, dynamic>{
      for (final key in value.keys.toList()..sort())
        key: _legacyContent(value[key]),
    };
  }
  return value;
}

// The root holds the most recent discovery for each party. Group once,
// including legacy IDs that themselves contain ':' without confusing them
// with a shorter campaign ID or a monster ID that contains ':'.
Map<String, Map<String, dynamic>> _partyDiscoveries(
  Object? source,
  Set<String> ids,
) {
  final groups = <String, Map<String, dynamic>>{};
  if (source is! Map<String, dynamic>) return groups;
  for (final entry in source.entries) {
    if (entry.value is! Map) continue;
    final key = entry.key;
    String? owner;
    for (
      var i = key.indexOf(':');
      i > 0 && i <= 512;
      i = key.indexOf(':', i + 1)
    ) {
      final id = key.substring(0, i);
      if (ids.contains(id)) owner = id;
    }
    if (owner != null) (groups[owner] ??= {})[key] = entry.value;
  }
  return groups;
}

Iterable<Map<String, dynamic>> _campaigns(Map<String, dynamic> saved) sync* {
  final campaigns = saved['campaigns'];
  if (campaigns is List && campaigns.isNotEmpty) {
    final activeId = saved['activeCampaignId'];
    final eyes = saved['occhiCaduti'];
    final records = campaigns.whereType<Map<String, dynamic>>();
    final ids = records.map((item) => item['id']).whereType<String>().toSet();
    const discoveries = 'monsterBookPartyDiscoveries',
        chests = 'partyChestCampaigns';
    final grouped = _partyDiscoveries(saved[discoveries], ids);
    final rootChests = saved[chests];
    for (final item in records) {
      final id = item['id'];
      if (id is! String || id.isEmpty) continue;
      if (item[discoveries] is Map || grouped.containsKey(id)) {
        item[discoveries] = <String, dynamic>{
          ...?_partyDiscoveries(item[discoveries], ids)[id],
          ...?grouped[id],
        };
      }
      final backupChests = item[chests];
      final chest = rootChests is Map && rootChests[id] is Map
          ? rootChests[id]
          : backupChests is Map
          ? backupChests[id]
          : null;
      if (backupChests is Map || chest is Map) {
        item[chests] = <String, dynamic>{if (chest is Map) id: chest};
      }
      // Keep the active block last, just like the normal load path. The UI
      // folds by Eye ID using the same game rule after the file is verified.
      final active =
          activeId == item['id'] ||
          ((activeId == null || activeId == '') && campaigns.length == 1);
      if (active && eyes is List && eyes.isNotEmpty) {
        final snapshot = item['occhiCaduti'];
        item['occhiCaduti'] = [if (snapshot is List) ...snapshot, ...eyes];
      }
      yield item;
    }
  } else if ((campaigns == null || campaigns is List && campaigns.isEmpty) &&
      (saved['oculumBackup'] == true || saved['multiScheda'] == true) &&
      saved['schedePersonaggio'] is List) {
    // Older multi-sheet exports predate the campaigns container. Preserve
    // sheet tags, state, diary and map data without importing global accounts.
    final legacy = <String, dynamic>{
      for (final field in const [
        'schedaCorrente',
        'schedePersonaggio',
        'occhiCaduti',
        'storySessionNotes',
        'worldClock',
        'pawnGuardians',
        'pawnDamageReceipts',
        'pawnPendingDamage',
        'pendingWingEscapeFalls',
        'modalitaMaster',
        'masterEnemyFullSheetVisibility',
        'masterPublicDiceVisible',
        'masterAskPublicDiceConfirmation',
        'selectedMasterInitiativeGroupId',
        'masterInitiativeManualOrder',
        'masterInitiativeRound',
        'masterInitiativeActiveIndex',
        'masterInitiativeManualCounter',
        'temporaryCombatResistanceEffects',
        'sessionMaterialByMaster',
        'mapMode',
        'mapImagePath',
        'mapImageName',
        'mapUrl',
        'mapSplitPanelCount',
        'mapSplitPanels',
        'mapNotes',
        'mapSaveSession',
        'mapSessionChoiceAsked',
        'mapPlayersCanManageOwnToken',
        'mapTokenSize',
        'mapWidthMeters',
        'mapHeightMeters',
        'mapFreeTokenMovement',
        'mapTokenSheetIndex',
        'localMapTokens',
        'vttState',
        'masterInitiativeGroups',
        'masterInitiativeTokens',
        'masterSessionNotes',
        'sheetSidebarFolders',
        'sheetSidebarPlacements',
        'recipes',
        'monsterBookCustomEntries',
        'monsterBookRemovedIds',
        'monsterBookPartyDiscoveries',
        'partyChestCampaigns',
      ])
        if (saved.containsKey(field)) field: saved[field],
      if (saved['recipes'] == null && saved['ricette'] is List)
        'recipes': saved['ricette'],
      'name': '${saved['campaignName'] ?? ''}'.trim().isEmpty
          ? 'Oculum'
          : saved['campaignName'],
    };
    final oldId = saved['activeCampaignId'];
    legacy['id'] = oldId is String && oldId.trim().isNotEmpty
        ? oldId
        : 'legacy_${_fingerprint(_legacyContent(legacy) as Map)}';
    // A legacy multi-sheet archive can still include the chests and book
    // discoveries of other rooms in its root. Only restore the selected one.
    if (oldId is String && oldId.trim().isNotEmpty) {
      final chests = legacy['partyChestCampaigns'];
      if (chests is Map) {
        legacy['partyChestCampaigns'] = <String, dynamic>{
          if (chests[oldId] is Map) oldId: chests[oldId],
        };
      }
      final discoveries = legacy['monsterBookPartyDiscoveries'];
      if (discoveries is Map) {
        final ids = {
          oldId,
          if (chests is Map) ...chests.keys.whereType<String>(),
        };
        legacy['monsterBookPartyDiscoveries'] =
            _partyDiscoveries(discoveries, ids)[oldId] ?? <String, dynamic>{};
      }
    }
    yield legacy;
  }
}

Iterable<(OculumCampaignInfo, Map<String, dynamic>)> _inspect(
  String raw,
) sync* {
  final saved = jsonDecode(raw);
  if (saved is! Map<String, dynamic>) return;
  final savedAt =
      DateTime.tryParse('${saved['savedAt'] ?? ''}') ??
      DateTime.tryParse('${saved['backupCreatedAt'] ?? ''}');
  for (final campaign in _campaigns(saved)) {
    final sheets = campaign['schedePersonaggio'];
    final id = campaign['id'];
    final name = campaign['name'];
    if (id is! String ||
        id.trim().isEmpty ||
        id.length > 512 ||
        id != id.trim() ||
        // The campaign loader casts this optional field to List.
        (campaign['sheetSidebarFolders'] != null &&
            campaign['sheetSidebarFolders'] is! List) ||
        name is! String ||
        name.trim().isEmpty ||
        sheets is! List ||
        sheets.isEmpty ||
        !sheets.every((s) => s is Map<String, dynamic> && s.isNotEmpty)) {
      continue;
    }
    yield (
      (
        id: id,
        title: name.trim(),
        sheets: sheets.length,
        timestamp:
            DateTime.tryParse(
              '${campaign['updatedAt'] ?? ''}',
            )?.millisecondsSinceEpoch ??
            savedAt?.millisecondsSinceEpoch ??
            0,
        revision:
            int.tryParse(
              '${campaign['saveRevision'] ?? saved['saveRevision'] ?? ''}',
            ) ??
            0,
        fingerprint: _fingerprint(campaign),
      ),
      campaign,
    );
  }
}

List<OculumCampaignInfo> _index(String raw) => [
  for (final entry in _inspect(raw)) entry.$1,
];

Map<String, dynamic>? _verifiedCampaign((String, OculumCampaignInfo) request) {
  for (final (metadata, campaign) in _inspect(request.$1)) {
    if (metadata == request.$2) return campaign;
  }
  return null;
}

class OculumCampaignScan {
  final _found = <String, OculumFoundCampaign>{};
  int invalid = 0;
  bool running = false;
  int _run = 0;

  List<OculumFoundCampaign> missing(Iterable<String> current) {
    final present = current.toSet();
    return _found.values
        .where((item) => !present.contains(item.meta.id))
        .toList()
      ..sort((a, b) => b.meta.timestamp.compareTo(a.meta.timestamp));
  }

  void cancel() {
    _run++;
    running = false;
  }

  Future<void> scan(
    Iterable<OculumBackupSource> sources, {
    bool append = false,
  }) async {
    final run = ++_run;
    running = true;
    if (!append) {
      _found.clear();
      invalid = 0;
    }
    try {
      for (final source in sources) {
        if (_run != run) break;
        try {
          final raw = await source.read();
          if (_run != run) break;
          if (raw == null) continue;
          final entries = await compute(_index, raw);
          if (_run != run) break;
          if (entries.isEmpty) invalid++;
          for (final entry in entries) {
            final old = _found[entry.id]?.meta;
            if (old == null ||
                entry.timestamp > old.timestamp ||
                entry.timestamp == old.timestamp &&
                    entry.revision > old.revision) {
              _found[entry.id] = OculumFoundCampaign(source, entry);
            }
          }
        } catch (_) {
          if (_run == run) invalid++;
        }
        // Yield between files even when compute runs on the browser isolate.
        await Future<void>.delayed(Duration.zero);
      }
    } finally {
      if (_run == run) running = false;
    }
  }
}

bool get oculumCanScanFolder =>
    !kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux);

const _backupTypes = [
  XTypeGroup(
    label: 'Oculum JSON',
    extensions: ['json'],
    uniformTypeIdentifiers: ['public.json'],
  ),
];

Future<List<OculumBackupSource>> oculumSelectBackups() async {
  final files = await openFiles(acceptedTypeGroups: _backupTypes);
  return [
    for (final file in files)
      (name: file.name, read: () => file.readAsString()),
  ];
}

Future<String?> oculumSelectBackupFolder() => getDirectoryPath();

/// Only the directory granted in the system picker, never subdirectories,
/// symlinks or arbitrary JSON files in that directory.
Future<List<OculumBackupSource>> oculumFolderBackups(String root) async {
  if (!oculumCanScanFolder || root.trim().isEmpty) return [];
  return _folderBackups(Directory(root));
}

// macOS has a read-only user-selected-files entitlement. Mobile platforms
// offer no file_selector Save As dialog. Their fallback stays inside the app.
bool get oculumPrivateBackupOnly =>
    !kIsWeb && (Platform.isMacOS || Platform.isAndroid || Platform.isIOS);

Future<Directory> _privateFolder() async {
  final base = await getApplicationSupportDirectory();
  final root = await base.resolveSymbolicLinks();
  return Directory(
    '$root${Platform.pathSeparator}oculum_exports$oculumProfileFileSuffix',
  );
}

Future<List<OculumBackupSource>> oculumPrivateBackups() async {
  if (!oculumPrivateBackupOnly) return [];
  final dir = await _privateFolder();
  if (!await dir.exists()) return [];
  return _folderBackups(dir);
}

Future<List<OculumBackupSource>> _folderBackups(Directory dir) async {
  final root = dir.path;
  if (!dir.isAbsolute ||
      dir.parent.path == dir.path ||
      await FileSystemEntity.type(root, followLinks: false) !=
          FileSystemEntityType.directory) {
    throw const FileSystemException('Invalid backup folder');
  }
  final expected = await dir.resolveSymbolicLinks();
  if (expected != root) throw const FileSystemException('Folder changed');
  final files = <OculumBackupSource>[];
  final exported = RegExp(r'^oculum_backup_[^/]+\.json$', caseSensitive: false);
  // Matches writeUpdateBackup on desktop and the downloaded web copy. Only
  // accept the 17- or 20-digit UTC stamp and the optional second snapshot.
  final updated = RegExp(
    oculumUsesIsolatedSaveProfile
        ? r'^Oculum-Test-\d{17}(?:\d{3})?(?:-recente)?\.json$'
        : r'^Oculum-(?:backup-)?\d{17}(?:\d{3})?(?:-recente)?\.json$',
    caseSensitive: false,
  );
  await for (final file in dir.list(followLinks: false)) {
    if (file is! File) continue;
    final name = file.uri.pathSegments.last;
    if (!exported.hasMatch(name) && !updated.hasMatch(name)) {
      continue;
    }
    files.add((
      name: name,
      read: () async {
        if (await FileSystemEntity.type(file.path, followLinks: false) !=
                FileSystemEntityType.file ||
            await file.parent.resolveSymbolicLinks() != expected) {
          throw const FileSystemException('Backup changed');
        }
        return file.readAsString();
      },
    ));
  }
  return files;
}

/// Clipboard failures must not disable the independent export channel.
Future<({bool copied, bool file})> oculumExportBackup({
  required Future<void> Function()? copy,
  required Future<bool> Function() save,
  required bool web,
}) async {
  final copying = copy == null
      ? Future<bool>.value(false)
      : Future<void>.sync(copy).then((_) => true, onError: (Object _) => false);
  Future<bool> write() async {
    try {
      return await save();
    } catch (_) {
      return false;
    }
  }

  // Start the web download during the original button gesture.
  final download = web ? write() : null;
  final copied = await copying;
  return (
    copied: copied,
    file: download != null ? await download : !copied && await write(),
  );
}

Future<bool> oculumSaveBackupFile(String name, String raw) async {
  if (kIsWeb) return false;
  final File target;
  if (oculumPrivateBackupOnly) {
    if (!RegExp(r'^oculum_backup_[0-9_]+\.json$').hasMatch(name)) return false;
    final folder = await _privateFolder();
    await folder.create(recursive: true);
    if (await FileSystemEntity.type(folder.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      return false;
    }
    target = File('${folder.path}${Platform.pathSeparator}$name');
  } else {
    final location = await getSaveLocation(
      suggestedName: name,
      acceptedTypeGroups: _backupTypes,
    );
    if (location == null) return false;
    target = File(location.path);
  }
  return oculumWriteNewBackup(target, raw);
}

@visibleForTesting
Future<bool> oculumWriteNewBackup(File target, String raw) async {
  await target.create(exclusive: true);
  await target.writeAsString(raw, flush: true);
  return await target.readAsString() == raw;
}

/// The updater owns this single, known directory. No directory picker, no
/// recursive traversal of Documents, and no UI side effects at startup.
Future<List<OculumBackupSource>> oculumUpdateBackups() async {
  if (kIsWeb || oculumUsesIsolatedSaveProfile) return [];
  final documents = await getApplicationDocumentsDirectory();
  final root = await documents.resolveSymbolicLinks();
  final folder = Directory('$root${Platform.pathSeparator}Oculum-update-backups');
  if (!await folder.exists()) return [];
  final names = RegExp(r'^Oculum-(\d{17}(?:\d{3})?)(-recente)?\.json$');
  final list=(await _folderBackups(folder))
      .where((source)=>names.hasMatch(source.name)).toList();
  // Sort on the numeric component, padding millisecond stamps to the same
  // width as microseconds, then prefer the copy just before installation.
  String order(String name) {
    final parts=names.firstMatch(name)!;
    return parts[1]!.padRight(20,'0') + (parts[2]==null?'0':'1');
  }
  return list..sort((a,b)=>order(b.name).compareTo(order(a.name)));
}
