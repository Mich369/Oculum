import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:oculum/services/oculum_download_artifacts.dart';
import 'package:oculum/widgets/oculum_web_downloads.dart';

const _base =
    'https://github.com/Mich369/Oculum/releases/download/oculum-build-123';
const _installer = 'Oculum-Aggiorna.exe';
final _hash = 'sha256:${'a' * 64}';

Map<String, dynamic> _group() => {
  'runId': 123,
  'commit': 'b' * 40,
  'workflow': 'Build distribution',
  'artifacts': [
    for (final name in [
      'Oculum-macOS',
      'Oculum-Windows',
      'Oculum-Linux',
      'Oculum-Android',
      'Oculum-Windows-Folder',
    ])
      {'name': name, 'bytes': 200, 'sha256': _hash, 'url': '$_base/$name.zip'},
  ],
  'incremental': [
    {
      'artifact': 'Oculum-Windows',
      'edition': 'normal',
      'url': '$_base/Oculum-Windows-Incrementale.json',
      'bytes': 42,
      'sha256': _hash,
    },
  ],
  'windowsInstaller': {
    'name': _installer,
    'bytes': 21507,
    'url': '$_base/$_installer',
    'sha256': _hash,
  },
};

MockClient _catalog(Map<String, dynamic> group) {
  final client = MockClient((request) async {
    expect(
      request.url.path,
      '/repos/Mich369/Oculum/releases/tags/oculum-downloads',
    );
    expect(request.headers.containsKey('authorization'), isFalse);
    return http.Response(
      jsonEncode({
        'draft': false,
        'body': '<!-- OCULUM_DOWNLOADS:${jsonEncode({'1': group})} -->',
      }),
      200,
    );
  });
  addTearDown(client.close);
  return client;
}

void main() {
  test(
    'the normal Windows installer leads the menu and retains the exact digest',
    () async {
      final group = _group();
      final artifacts = await oculumFetchDownloadArtifacts(_catalog(group));
      expect(artifacts.first.name, _installer);
      expect(artifacts.first.url.toString(), '$_base/$_installer');
      expect(artifacts.first.bytes, 21507);
      expect(artifacts.first.sha256, _hash);
      expect(artifacts[1].name, 'Oculum-macOS');
      expect(artifacts.length, 6);
    },
  );

  test(
    'a malformed installer or index never hides the verified ZIP fallback',
    () async {
      final cases = <void Function(Map<String, dynamic>)>[
        (g) => g.remove('windowsInstaller'),
        (g) => g['windowsInstaller']['bytes'] = 0,
        (g) => g['windowsInstaller']['bytes'] = 1024 * 1024 + 1,
        (g) => g['windowsInstaller']['bytes'] = '100',
        (g) => g['windowsInstaller']['name'] = 'Oculum-Setup.exe',
        (g) => g['windowsInstaller']['url'] = '$_base/$_installer?download',
        (g) => g['windowsInstaller']['url'] =
            'https://example.invalid/$_installer',
        (g) => g['windowsInstaller']['url'] =
            '${_base.replaceFirst('123', '122')}/$_installer',
        (g) => g['windowsInstaller']['sha256'] = 'a' * 64,
        (g) => g['windowsInstaller']['sha256'] = '$_hash\n',
        (g) => g['windowsInstaller']['sha256'] = _hash.toUpperCase(),
        (g) => g['incremental'] = {},
        (g) => g.remove('incremental'),
        (g) => g['incremental'].first['artifact'] = 'Oculum-Test-Windows',
        (g) => g['incremental'].first['edition'] = 'test',
        (g) => g['incremental'].first['url'] =
            '$_base/Oculum-Test-Windows-Incrementale.json',
        (g) => g['incremental'].first['bytes'] = 12 * 1024 * 1024 + 1,
        (g) => g['incremental'].first['sha256'] = 'bad',
        (g) => g['incremental'].add(g['incremental'].first),
        (g) => g['artifacts'].removeLast(),
        (g) => g['artifacts'].last.remove('sha256'),
        (g) => g['artifacts'].add({
          ...g['artifacts'].last as Map<String, Object>,
          'url': 'https://example.invalid',
        }),
      ];
      for (final (number, change) in cases.indexed) {
        final group = _group();
        change(group);
        final artifacts = await oculumFetchDownloadArtifacts(_catalog(group));
        final names = artifacts.map((a) => a.name);
        expect(names, isNot(contains(_installer)), reason: 'case $number');
        expect(names, contains('Oculum-Windows'), reason: 'case $number');
      }
    },
  );

  test(
    'duplicate required package with a different URL blocks the whole group',
    () async {
      for (final index in [0, 5]) {
        final group = _group();
        (group['artifacts'] as List).insert(index, {
          'name': 'Oculum-Android',
          'bytes': 123,
          'url': 'https://example.invalid/download',
        });
        expect(await oculumFetchDownloadArtifacts(_catalog(group)), isEmpty);
      }
    },
  );

  testWidgets(
    'the web menu gives the executable a useful size at phone width',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: OculumWebDownloads(client: _catalog(_group()))),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('oculum_public_downloads')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Oculum-Aggiorna.exe · 22 KiB'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Installa o aggiorna Windows'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
    skip: !kIsWeb,
  );

  test(
    'public downloads include reviewed build outputs from a mixed catalog',
    () async {
      const platformNames = [
        'Oculum-macOS',
        'Oculum-Windows',
        'Oculum-Linux',
        'Oculum-Android',
        'Oculum-Web',
        'Oculum-iOS-unsigned',
        'Oculum-Windows-Folder',
        'Oculum-Android-AAB',
        'Oculum-UI-Catture',
        'Oculum-Verifica-Mostri',
      ];
      final group = {
        'runId': 123,
        'commit': 'a' * 40,
        'workflow': 'Build distribution',
        'artifacts': [
          for (final name in [
            'Oculum-Windows-Folders',
            'Oculum-Altro',
            'Oculum-Test-Windows',
            'Oculum-Test-Windows-Folder',
            ...platformNames.reversed,
          ])
            {
              'name': name,
              'bytes': 200,
              'url':
                  'https://github.com/Mich369/Oculum/releases/download/oculum-build-123/$name.zip',
            },
        ],
      };
      var calls = 0;
      final client = MockClient((request) async {
        calls++;
        expect(request.url.host, 'api.github.com');
        expect(request.headers.containsKey('authorization'), isFalse);
        return http.Response(
          jsonEncode({
            'draft': false,
            'body': '<!-- OCULUM_DOWNLOADS:${jsonEncode({'1': group})} -->',
          }),
          200,
        );
      });
      addTearDown(client.close);
      final result = await oculumFetchDownloadArtifacts(client);
      expect(calls, 1);
      expect(result.map((item) => item.name), platformNames);
      expect(result.first.url.path, contains('/releases/download/'));
      expect(result.every((item) => item.bytes == 200), isTrue);
    },
  );

  test(
    'a partial publication stays in maintenance until all four required platforms exist',
    () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'draft': false,
            'body':
                '<!-- OCULUM_DOWNLOADS:${jsonEncode({
                  '1': {
                    'runId': 123,
                    'commit': 'a' * 40,
                    'workflow': 'Build distribution',
                    'artifacts': [
                      {'name': 'Oculum-Windows', 'bytes': 200, 'url': 'https://github.com/Mich369/Oculum/releases/download/oculum-build-123/Oculum-Windows.zip'},
                    ],
                  },
                })} -->',
          }),
          200,
        ),
      );
      addTearDown(client.close);
      expect(await oculumFetchDownloadArtifacts(client), isEmpty);
    },
  );

  test('an API error is surfaced without returning a stale download', () async {
    final client = MockClient((_) async => http.Response('{}', 403));
    addTearDown(client.close);
    await expectLater(oculumFetchDownloadArtifacts(client), throwsStateError);
  });
}
