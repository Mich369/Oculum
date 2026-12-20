import 'package:shared_preferences/shared_preferences.dart';
import 'oculum_save_profile.dart';

const oculumCumulativeLogAsset = 'assets/update/oculum_cumulative_log.md';
const oculumCumulativeLogBaseline = 'b917217d98d16861a5bbaf1706d78825d883c970';
const oculumBuildId = String.fromEnvironment('OculumBuildId');

/// A local rebuild can change content without changing its Git source commit.
/// Official builds without a content fingerprint retain their previous key.
String oculumVersionLogIdentity(
  String sourceCommit, {
  String buildId = oculumBuildId,
}) {
  final commit = sourceCommit.trim();
  final fingerprint = buildId.trim().toLowerCase();
  if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(fingerprint)) return commit;
  return '$commit@$fingerprint';
}

String get oculumUpdateLogSeenKey =>
    oculumProfiledStorageKey('oculum_update_log_seen_commit_v1');

bool oculumShouldShowVersionLog(
  SharedPreferences prefs,
  String version, {
  String? storageKey,
}) =>
    version.trim().isNotEmpty &&
    prefs.getString(storageKey ?? oculumUpdateLogSeenKey) != version;

Future<void> oculumRememberVersionLog(
  SharedPreferences prefs,
  String version, {
  String? storageKey,
}) async {
  if (version.trim().isNotEmpty) {
    await prefs.setString(storageKey ?? oculumUpdateLogSeenKey, version);
  }
}

/// A cold Web start can take several seconds to read the bundled log.
/// Bound the wait, and only persist the version after a dialog was displayed.
Future<void> oculumPresentVersionLog({
  required Future<SharedPreferences> preferences,
  required String version,
  required Future<String> Function() load,
  required Future<void>? Function(String text) show,
}) async {
  if (version.isEmpty) return;
  const readLimit = Duration(seconds: 12);
  final prefs = await preferences.timeout(const Duration(seconds: 3));
  if (!oculumShouldShowVersionLog(prefs, version)) return;
  final text = await load().timeout(readLimit);
  if (text.trim().isEmpty) return;
  final closed = show(text);
  if (closed == null) return;
  await closed;
  await oculumRememberVersionLog(
    prefs,
    version,
  ).timeout(const Duration(seconds: 3));
}

String oculumReadableUpdateLog(String markdown) => markdown
    .replaceAllMapped(
      RegExp(r'\[([^\]]+)\]\([^\)]+\)'),
      (match) => match.group(1)!,
    )
    .replaceAll(RegExp(r'^#{1,6}\s+', multiLine: true), '')
    .replaceAllMapped(
      RegExp(r'\*\*([^*\r\n]+)\*\*'),
      (match) => match.group(1)!,
    )
    .replaceAll('`', '')
    .replaceAll('→', '->')
    .trim();
