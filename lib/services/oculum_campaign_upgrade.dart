import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'oculum_campaign_scan.dart';
import 'oculum_save_profile.dart';

// The list belongs to this installation. It contains neither paths, account
// names, campaign names nor character data. It never travels with a save.
String _stamp(String value) =>
    base64Url.encode(SHA256Digest().process(utf8.encode(value)));

String? _id(Object? raw) {
  if (raw is! String ||
      raw.trim().isEmpty ||
      raw.trim() != raw ||
      raw.length > 512) {
    return null;
  }
  return raw;
}

bool _forOwner(Map row, String? owner) {
  final id = row['campaignDirectoryOwnerId'];
  return id == null || id == '' || id == owner;
}

bool _archived(Map row) {
  final stamp = row['archivedAt'];
  return stamp != null && stamp != '' && stamp != false;
}

Set<String> _present(Iterable<Map> campaigns, String? owner) => {
  for (final row in campaigns)
    if (_forOwner(row, owner))
      if (_id(row['id']) case final String id) _stamp(id),
};

/// Read only campaign identity metadata. The much more expensive per-record
/// fingerprint is computed by Find campaigns only when the user requests it.
Set<String> _readRoster((String, String?) request) {
  final (raw, owner) = request;
  final data = jsonDecode(raw);
  if (data is! Map) throw const FormatException('Unknown backup');
  final rows = data['campaigns'];
  if (rows is List && rows.isNotEmpty) {
    return {
      for (final row in rows.whereType<Map>())
        if (_forOwner(row, owner) &&
            !_archived(row) &&
            row['schedePersonaggio'] is List &&
            (row['schedePersonaggio'] as List).whereType<Map>().isNotEmpty)
          if (_id(row['id']) case final String id) _stamp(id),
    };
  }
  // Old exports with no campaign ID cannot safely be deduplicated against
  // a migrated, renamed character. They remain available to manual search.
  if ((data['multiScheda'] == true || data['oculumBackup'] == true) &&
      _forOwner(data, owner) &&
      !_archived(data) &&
      data['schedePersonaggio'] is List &&
      (data['schedePersonaggio'] as List).whereType<Map>().isNotEmpty) {
    final id = _id(data['activeCampaignId']);
    if (id != null) return {_stamp(id)};
  }
  return {};
}

/// A successful *local write* is the only event allowed to retire a known ID.
/// A truncated save, a fallback, an older client or an interrupted upgrade
/// cannot silently shorten this list. Reread it after async file operations.
class OculumCampaignUpgrade {
  OculumCampaignUpgrade(this.prefs, this.owner);

  final SharedPreferences prefs;
  final String? owner;
  Set<String> _unresolved = const {};

  // Retain only the hashed candidates from this check. A copy can arrive
  // through Settings or a local restore while the notice is still visible.
  int remaining(Iterable<Map> current) {
    if (_unresolved.isEmpty) return 0;
    final live = _present(current, owner);
    return _unresolved.where((id) => !live.contains(id)).length;
  }

  String get _key => oculumProfiledStorageKey(
    'oculum.campaign.inventory.v1.${_stamp(owner == null ? 'local' : 'user:$owner')}',
  );

  ({String build, Set<String> known, Set<String> removed}) _read() {
    final raw = prefs.get(_key);
    if (raw is String) {
      try {
        final map = jsonDecode(raw);
        if (map is Map) {
          Set<String> keys(String field) => map[field] is List
              ? (map[field] as List)
                    .whereType<String>()
                    .where((s) => s.length == 44)
                    .toSet()
              : {};
          if (map['known'] is List &&
              map['removed'] is List &&
              map['build'] is String) {
            return (
              build: map['build'] as String,
              known: keys('known'),
              removed: keys('removed'),
            );
          }
        }
      } on FormatException {
        // Invalid preferences must not block startup or delete a save.
      }
    }
    return (build: '', known: <String>{}, removed: <String>{});
  }

  bool due(String build) => build.isNotEmpty && _read().build != build;
  bool get hadCampaigns => _read().known.isNotEmpty;

  Future<bool> _write(String build, Set<String> known, Set<String> removed) {
    final value = jsonEncode({
      'build': build,
      'known': known.toList()..sort(),
      'removed': removed.toList()..sort(),
    });
    if (prefs.get(_key) == value) return Future.value(true);
    return prefs.setString(_key, value);
  }

  Future<bool> recordConfirmed(
    Iterable<Map> confirmed, {
    Iterable<String> intentionallyDeleted = const [],
  }) {
    final old = _read();
    final live = _present(confirmed, owner);
    if (live.isEmpty && intentionallyDeleted.isEmpty) return Future.value(true);
    final removed = old.removed
      ..addAll(intentionallyDeleted.where((id) => _id(id) != null).map(_stamp))
      ..removeAll(live);
    final known = old.known
      ..addAll(live)
      ..removeAll(removed);
    final pending = _unresolved;
    final result = _write(old.build, known, removed);
    if (pending.isEmpty) return result;
    return result.then((saved) {
      // A speculative import can roll back. Only retire this notice after a
      // confirmed save, without touching a newer scan that overtook the write.
      if (saved && identical(pending, _unresolved)) {
        pending
          ..removeAll(live)
          ..removeAll(removed);
      }
      return saved;
    });
  }

  /// A comparison is requested once per installed revision. Never mark a
  /// cancelled, unreadable or partial pass as a complete check.
  Future<({int missing, int unreadable, bool cancelled})> check({
    required String build,
    required Iterable<Map> Function() current,
    required Iterable<OculumBackupSource> sources,
    required bool Function() active,
    String? loadedRaw,
    bool incomplete = false,
  }) async {
    const cancelled = (missing: 0, unreadable: 0, cancelled: true);
    if (!active()) return cancelled;
    final found = <String>{};
    var unreadable = incomplete ? 1 : 0;
    for (final source in sources) {
      if (!active()) return cancelled;
      try {
        final raw = await source.read();
        if (!active()) return cancelled;
        if (raw == null || raw.isEmpty || raw == loadedRaw) continue;
        final roster = await compute(_readRoster, (
          raw,
          owner,
        ), debugLabel: 'oculum-campaign-list');
        found.addAll(roster);
      } catch (_) {
        unreadable++;
      }
      await Future<void>.delayed(Duration.zero);
    }
    if (!active()) return cancelled;
    final old = _read();
    final live = _present(current(), owner);
    final candidates = {...old.known, ...found}
      ..removeAll(old.removed)
      ..removeAll(live);
    final known = old.known;
    final removed = old.removed;
    // The first-run blank sheet has a generated campaign ID before a save
    // exists. Compare it above, but only a verified load/write can remember it.
    if (loadedRaw != null && loadedRaw.isNotEmpty) {
      known.addAll(live);
      removed.removeAll(live);
    }
    final stamp = unreadable == 0 ? build : old.build;
    var written = false;
    try {
      written = await _write(stamp, known, removed);
    } catch (_) {
      // The preference cache can change before the platform write fails.
    }
    if (!written) unreadable++;
    if ((!active() || !written) && stamp != old.build) {
      // Invalidate only our stamp. A concurrent confirmed save or deliberate
      // removal can already have changed the inventory in this same scope.
      final currentRecord = _read();
      if (currentRecord.build == stamp) {
        try {
          await _write(old.build, currentRecord.known, currentRecord.removed);
        } catch (_) {
          // A diagnostic preference error must never disturb a local save.
        }
      }
    }
    if (!active()) return cancelled;
    // A restore or deletion can finish during the preference write.
    final latest = _read();
    candidates.removeAll(latest.removed);
    candidates.removeAll(_present(current(), owner));
    _unresolved = candidates;
    return (
      missing: candidates.length,
      unreadable: unreadable,
      cancelled: false,
    );
  }
}
