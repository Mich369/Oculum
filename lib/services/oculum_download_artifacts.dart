import 'dart:convert';
import 'package:http/http.dart' as http;

const oculumBuildDownloadsUrl =
    'https://github.com/Mich369/Oculum/releases/tag/oculum-downloads';
const _requiredArtifactNames = <String>[
  'Oculum-macOS',
  'Oculum-Windows',
  'Oculum-Linux',
  'Oculum-Android',
];

const _extraArtifactNames = <String>[
  'Oculum-Web',
  'Oculum-iOS-unsigned',
  'Oculum-Windows-Folder',
  'Oculum-Android-AAB',
  'Oculum-UI-Catture',
  'Oculum-Verifica-Mostri',
];
const _windowsInstallerName = 'Oculum-Aggiorna.exe';
const _windowsIncrementalBootstrapName =
    'Oculum-Aggiornamento-Incrementale-Windows';

const oculumCumulativeUpdateLogUrl =
    'https://github.com/Mich369/Oculum/blob/main/docs/REGISTRO_AGGIORNAMENTI.md';

class OculumDownloadArtifact {
  const OculumDownloadArtifact(this.name, this.bytes, this.url, {this.sha256});
  final String name;
  final int bytes;
  final Uri url;
  final String? sha256;

  bool get isWindowsInstaller => name == _windowsInstallerName;
}

/// The public menu and the installer must refer to the same distribution.
/// Test builds are historical and can only be used by the Test client.
class OculumPublishedBuild {
  OculumPublishedBuild._(this.run, this.commit, this.group, this.entries);
  final int run;
  final String commit;
  final Map group;
  final Map<String, Map> entries;

  String get base =>
      'https://github.com/Mich369/Oculum/releases/download/oculum-build-$run';

  static final _digest = RegExp(r'^(?:sha256:)?[a-f0-9]{64}$');

  static bool _hasDigest(Object? value) =>
      value is String &&
      value.length == 71 &&
      RegExp(r'^sha256:[a-f0-9]{64}$').hasMatch(value);

  /// No generic executable links. Match the installer to the same normal index
  /// and runtime used by the desktop client, leaving historical ZIPs available.
  OculumDownloadArtifact? get windowsInstaller {
    final installer = group['windowsInstaller'];
    final references = group['incremental'];
    if (installer is! Map ||
        installer.length != 4 ||
        installer['name'] != _windowsInstallerName ||
        installer['url'] != '$base/$_windowsInstallerName' ||
        !_hasDigest(installer['sha256']) ||
        !_hasDigest(entries['Oculum-Windows']?['sha256']) ||
        !_hasDigest(entries['Oculum-Windows-Folder']?['sha256']) ||
        references is! List) {
      return null;
    }
    final bytes = installer['bytes'];
    if (bytes is! int || bytes < 1 || bytes > 1024 * 1024) return null;
    final options = references.whereType<Map>().where(
      (i) => i['artifact'] == 'Oculum-Windows' || i['edition'] == 'normal',
    );
    if (options.length != 1) return null;
    final index = options.single;
    final size = index['bytes'];
    if (index['artifact'] != 'Oculum-Windows' ||
        index['edition'] != 'normal' ||
        index['url'] != '$base/Oculum-Windows-Incrementale.json' ||
        size is! int ||
        size < 1 ||
        size > 12 * 1024 * 1024 ||
        !_hasDigest(index['sha256'])) {
      return null;
    }
    return OculumDownloadArtifact(
      _windowsInstallerName,
      bytes,
      Uri.parse('$base/$_windowsInstallerName'),
      sha256: installer['sha256'] as String,
    );
  }

  static OculumPublishedBuild? parse(Map release) {
    if (release['draft'] != false || release['prerelease'] == true) return null;
    final body = release['body'];
    const marker = '<!-- OCULUM_DOWNLOADS:';
    if (body is! String) return null;
    final start = body.indexOf(marker);
    if (start < 0 || start != body.lastIndexOf(marker)) return null;
    final payload = body.substring(start + marker.length);
    final end = payload.indexOf(' -->');
    if (end < 0) return null;
    final dynamic catalog;
    try {
      catalog = jsonDecode(payload.substring(0, end));
    } on FormatException {
      return null;
    }
    if (catalog is! Map) return null;
    // Select before checking completeness. Never substitute an older release
    // while the current one is incomplete, nor combine different runs.
    Map? latest;
    var run = 0;
    for (final group in catalog.values.whereType<Map>()) {
      if (group['workflow'] != 'Build distribution') continue;
      final rawId = '${group['runId']}';
      final id = int.tryParse(rawId, radix: 10);
      if (id == null || id < 1 || '$id' != rawId) return null;
      if (id == run) latest = null;
      if (id > run) {
        latest = group;
        run = id;
      }
    }
    if (latest == null) return null;
    final commit = latest['commit'];
    final items = latest['artifacts'];
    if (commit is! String ||
        !RegExp(r'^[a-f0-9]{40}$').hasMatch(commit) ||
        items is! List) {
      return null;
    }
    final entries = <String, Map>{};
    final build = OculumPublishedBuild._(run, commit, latest, entries);
    final seen = <String>{};
    for (final item in items.whereType<Map>()) {
      final name = item['name'];
      if (name is! String ||
          (!_requiredArtifactNames.contains(name) &&
              !_extraArtifactNames.contains(name) &&
              name != 'Oculum-Test-Windows' &&
              name != 'Oculum-Test-Windows-Folder')) {
        continue;
      }
      // A malformed duplicate still makes this package ambiguous.
      if (!seen.add(name)) {
        entries.remove(name);
        continue;
      }
      if (item['url'] != '${build.base}/$name.zip') continue;
      final bytes = item['bytes'];
      if (bytes is! int || bytes <= 0 || bytes >= 2 * 1024 * 1024 * 1024) {
        continue;
      }
      // Old menus can lack hashes. The installer always requires one.
      final digest = item['sha256'];
      if (item.containsKey('sha256') &&
          (digest is! String || !_digest.hasMatch(digest))) {
        continue;
      }
      entries[name] = item;
    }
    return _requiredArtifactNames.every(entries.containsKey) ? build : null;
  }
}

/// Public metadata only: downloading happens on GitHub, never through Supabase.
Future<List<OculumDownloadArtifact>> oculumFetchDownloadArtifacts(
  http.Client client,
) async {
  const api =
      'https://api.github.com/repos/Mich369/Oculum/releases/tags/oculum-downloads';
  Future<Map<String, dynamic>> read(String url) async {
    final response = await client
        .get(
          Uri.parse(url),
          headers: const {'Accept': 'application/vnd.github+json'},
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode == 404) return <String, dynamic>{};
    if (response.statusCode != 200) {
      throw StateError(
        'Download metadata unavailable (${response.statusCode})',
      );
    }
    return Map<String, dynamic>.from(jsonDecode(response.body) as Map);
  }

  final build = OculumPublishedBuild.parse(await read(api));
  if (build == null) return const [];
  final group = build.group;
  final bootstrap = group['windowsIncrementalBootstrap'];
  final bootstrapUrl = '${build.base}/$_windowsIncrementalBootstrapName.zip';
  final bootstrapBytes = bootstrap is Map ? bootstrap['bytes'] : null;
  final verifiedBootstrap =
      bootstrap is Map &&
      bootstrap['name'] == _windowsIncrementalBootstrapName &&
      bootstrap['url'] == bootstrapUrl &&
      bootstrapBytes is int &&
      bootstrapBytes > 0 &&
      bootstrapBytes <= 512 * 1024 &&
      RegExp(r'^sha256:[a-f0-9]{64}$').hasMatch('${bootstrap['sha256']}');
  return [
    ?build.windowsInstaller,
    for (final name in [..._requiredArtifactNames, ..._extraArtifactNames])
      if (build.entries[name] case final Map item)
        OculumDownloadArtifact(
          name,
          item['bytes'] as int,
          Uri.parse(item['url'] as String),
        ),
    if (verifiedBootstrap)
      OculumDownloadArtifact(
        'Aggiornamento incrementale Windows',
        bootstrapBytes,
        Uri.parse(bootstrapUrl),
      ),
  ];
}
