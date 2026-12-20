import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:oculum/services/oculum_app_update.dart';
import 'package:oculum/services/oculum_download_artifacts.dart';

void main() {
  const platforms = [
    'Oculum-Windows',
    'Oculum-Android',
    'Oculum-macOS',
    'Oculum-Linux',
  ];
  final installed = 'a' * 40;

  Map<String, dynamic> group(int id, {bool legacy = false}) => {
    'workflow': 'Build distribution',
    'runId': id,
    'commit': 'b' * 40,
    'artifacts': [
      for (final name in [
        ...platforms,
        if (legacy) 'Oculum-Test-Windows',
        'Oculum-Windows-Folder',
        'Oculum-Web',
      ])
        {
          'name': name,
          'bytes': 120,
          'sha256': 'sha256:${'d' * 64}',
          'url':
              'https://github.com/Mich369/Oculum/releases/download/oculum-build-$id/$name.zip',
        },
    ],
  };

  http.Client channel(Map<String, dynamic> catalog, {bool preview = false}) {
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path.contains('/compare/')) {
        return http.Response('{"status":"ahead"}', 200);
      }
      if (path.endsWith('/branches/main')) return http.Response('{}', 200);
      expect(path, endsWith('/releases/tags/oculum-downloads'));
      return http.Response(
        jsonEncode({
          'draft': false,
          'prerelease': preview,
          'body': '<!-- OCULUM_DOWNLOADS:${jsonEncode(catalog)} -->',
        }),
        200,
      );
    });
    addTearDown(client.close);
    return client;
  }

  for (final platform in platforms) {
    test('$platform receives a normal release without Windows Test', () async {
      final update = await oculumCheckAppUpdate(
        channel({'new': group(42)}),
        platform,
        currentCommit: installed,
      );
      expect(update?.url, endsWith('oculum-build-42/$platform.zip'));
    });
  }

  test('a retired Test client cannot silently migrate to normal', () async {
    final result = await oculumCheckAppUpdate(
      channel({'new': group(42)}),
      'Oculum-Test-Windows',
      currentCommit: installed,
    );
    expect(result, isNull);
  });

  test(
    'public menu and updater agree on newest run regardless of JSON order',
    () async {
      final client = channel({
        'old': group(20, legacy: true),
        'new': group(42),
      });
      final menu = await oculumFetchDownloadArtifacts(client);
      expect(menu, isNotEmpty);
      expect(
        menu.every((item) => item.url.path.contains('oculum-build-42/')),
        isTrue,
      );
      expect(
        (await oculumCheckAppUpdate(
          client,
          platforms.first,
          currentCommit: installed,
        ))?.runId,
        42,
      );
    },
  );

  test('a prerelease never appears in the public menu', () async {
    expect(
      await oculumFetchDownloadArtifacts(
        channel({'x': group(42)}, preview: true),
      ),
      isEmpty,
    );
  });

  test('two entries claiming the latest run block both clients', () async {
    final client = channel({'one': group(42), 'two': group(42)});
    expect(await oculumFetchDownloadArtifacts(client), isEmpty);
    expect(
      await oculumCheckAppUpdate(
        client,
        platforms.first,
        currentCommit: installed,
      ),
      isNull,
    );
  });

  test('truncated or ambiguous catalog cannot redirect a release', () {
    final valid = '<!-- OCULUM_DOWNLOADS:${jsonEncode({'one': group(42)})} -->';
    for (final body in [
      '<!-- OCULUM_DOWNLOADS:{ -->',
      '$valid$valid',
      valid.substring(0, valid.length - 4),
    ]) {
      expect(
        OculumPublishedBuild.parse({'draft': false, 'body': body}),
        isNull,
      );
    }
  });

  for (final defect in [
    'missing macOS',
    'zero bytes',
    'invalid duplicate first',
    'oversize',
    'invalid run id',
    'invalid sha256',
    'duplicate',
    'not a list',
    'wrong run',
  ]) {
    test(
      'reject $defect without falling back to an older or mixed release',
      () async {
        final current = group(42, legacy: true);
        final artifacts = current['artifacts'] as List;
        switch (defect) {
          case 'missing macOS':
            artifacts.removeWhere((a) => a['name'] == 'Oculum-macOS');
          case 'zero bytes':
            artifacts.first['bytes'] = 0;
          case 'invalid duplicate first':
            artifacts.insert(0, {
              ...artifacts.first as Map<String, Object>,
              'bytes': 0,
            });
          case 'oversize':
            artifacts.first['bytes'] = 2 * 1024 * 1024 * 1024;
          case 'invalid run id':
            current['runId'] = '42oops';
          case 'invalid sha256':
            artifacts.first['sha256'] = 'invalid';
          case 'duplicate':
            artifacts.add({
              ...artifacts.first as Map<String, Object>,
              'bytes': 999,
            });
          case 'not a list':
            current['artifacts'] = {};
          case 'wrong run':
            artifacts.first['url'] = group(20)['artifacts'][0]['url'];
        }
        final client = channel({
          'new': current,
          'old': group(20, legacy: true),
        });
        expect(await oculumFetchDownloadArtifacts(client), isEmpty);
        expect(
          await oculumCheckAppUpdate(
            client,
            'Oculum-Android',
            currentCommit: installed,
          ),
          isNull,
        );
      },
    );
  }
}
