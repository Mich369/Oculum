import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

String localReviewStorageKey(List<String> scope) =>
    'oculum.review.v1.${sha256.convert(utf8.encode(jsonEncode(scope)))}';

/// Only these settings cross the persistence boundary. Neither the engine
/// selection nor the text, proposals or causes are ever saved.
class LocalEditorMemory {
  static const prioritiesAllowed = [
    'spelling',
    'clarity',
    'target',
    'duration',
    'cost',
    'cooldown',
  ];
  static const styles = ['clean', 'clear', 'structured'];
  String detail = 'short', focus = 'all';
  int revision = 0;
  final priorities = <String>{};
  String? accepted, rejected;

  Map<String, dynamic> get preferences => {
    'revision': revision,
    'detail': detail == 'full' ? 'full' : 'short',
    'focus': const {'rules', 'style'}.contains(focus) ? focus : 'all',
    'priorities': priorities.where(prioritiesAllowed.contains).take(4).toList(),
  };
  String encode() => jsonEncode({
    'consent': true,
    ...preferences,
    if (styles.contains(accepted)) 'acceptedStyle': accepted,
    if (styles.contains(rejected)) 'rejectedStyle': rejected,
  });
  static LocalEditorMemory? decode(String? raw) {
    if (raw == null || raw.length > 512) return null;
    try {
      final data = jsonDecode(raw);
      if (data is! Map || data['consent'] != true) return null;
      final value = LocalEditorMemory();
      if (data['revision'] case final int n when n >= 0) value.revision = n;
      if (data['detail'] == 'full') value.detail = 'full';
      if (const {'rules', 'style'}.contains(data['focus'])) {
        value.focus = data['focus'];
      }
      if (styles.contains(data['acceptedStyle'])) {
        value.accepted = data['acceptedStyle'];
      }
      if (styles.contains(data['rejectedStyle'])) {
        value.rejected = data['rejectedStyle'];
      }
      final list = data['priorities'];
      if (list is List) {
        value.priorities.addAll(
          list.whereType<String>().where(prioritiesAllowed.contains).take(4),
        );
      }
      return value;
    } on FormatException {
      return null;
    }
  }

  // Preserve order even while closing/reopening a panel on the same sheet.
  static final _localKey = RegExp(r'^oculum\.review\.v1\.[0-9a-f]{64}$');
  static Future<void>? _tail;
  static Future<LocalEditorMemory?> load(String key) async {
    if (!_localKey.hasMatch(key)) return null;
    if (_tail case final pending?) await pending;
    return decode((await SharedPreferences.getInstance()).getString(key));
  }

  static Future<void> save(
    String key,
    LocalEditorMemory? choice,
    bool Function() current,
  ) {
    if (!_localKey.hasMatch(key)) {
      throw ArgumentError('invalid review namespace');
    }
    final raw = choice?.encode();
    final pending = (_tail ?? Future<void>.value()).then((_) async {
      final prefs = await SharedPreferences.getInstance();
      // Confirmed revocation must still delete its *old* key after navigation.
      if (raw != null && !current()) return;
      final ok = raw == null
          ? await prefs.remove(key)
          : await prefs.setString(key, raw);
      if (!ok) throw StateError('preferences');
    });
    final queued = pending.catchError((Object _) {});
    _tail = queued;
    queued.then((_) {
      if (identical(_tail, queued)) _tail = null;
    });
    return pending;
  }
}
