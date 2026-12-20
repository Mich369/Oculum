import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:oculum/services/oculum_app_update.dart';

void main() {
  const old = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
  const newer = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
  const runUrl =
      'https://github.com/Mich369/Oculum/releases/download/oculum-build-123';
  const requiredNames = [
    'Oculum-Windows',
    'Oculum-Android',
    'Oculum-macOS',
    'Oculum-Linux',
  ];
  String release({
    String commit = newer,
    String hash =
        'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc',
    bool legacyTest = false,
    void Function(Map<String, dynamic>)? edit,
  }) {
    final group = <String, dynamic>{
      'workflow': 'Build distribution',
      'commit': commit,
      'runId': 123,
      'artifacts': [
        for (final name in [
          ...requiredNames,
          if (legacyTest) 'Oculum-Test-Windows',
        ])
          {
            'name': name,
            'bytes': 100,
            'sha256': 'sha256:$hash',
            'url': '$runUrl/$name.zip',
          },
      ],
    };
    edit?.call(group);
    return jsonEncode({
      'draft': false,
      'prerelease': false,
      'body': '<!-- OCULUM_DOWNLOADS: ${jsonEncode({'1': group})} -->',
    });
  }

  Future<OculumAppUpdate?> checkRelease(String catalog, String artifact) {
    final client = MockClient((request) async {
      expect(request.url.host, 'api.github.com');
      if (request.url.path.endsWith('/releases/tags/oculum-downloads')) {
        return http.Response(catalog, 200);
      }
      expect(request.url.path, '/repos/Mich369/Oculum/compare/$old...$newer');
      return http.Response('{"status":"ahead"}', 200);
    });
    addTearDown(client.close);
    return oculumCheckAppUpdate(client, artifact, currentCommit: old);
  }

  test(
    'normal releases update all platforms without switching a Test app',
    () async {
      final catalog = release();
      for (final name in requiredNames) {
        final result = await checkRelease(catalog, name);
        expect(result?.url, '$runUrl/$name.zip');
        expect(result?.commit, newer);
        expect(result?.sha256, 'c' * 64);
      }
      expect(await checkRelease(catalog, 'Oculum-Test-Windows'), isNull);
    },
  );

  test(
    'normal Windows discovers ranges without the legacy Test package',
    () async {
      final catalog = release(
        edit: (group) {
          (group['artifacts'] as List).add({
            'name': 'Oculum-Windows-Folder',
            'bytes': 200,
            'sha256': 'sha256:${'d' * 64}',
            'url': '$runUrl/Oculum-Windows-Folder.zip',
          });
          group['incremental'] = [
            {
              'artifact': 'Oculum-Windows',
              'edition': 'normal',
              'bytes': 42,
              'sha256': 'sha256:${'e' * 64}',
              'url': '$runUrl/Oculum-Windows-Incrementale.json',
            },
          ];
        },
      );
      final result = await checkRelease(catalog, 'Oculum-Windows');
      expect(result?.url, '$runUrl/Oculum-Windows.zip');
      expect(result?.incremental?.edition, 'normal');
      expect(result?.incremental?.packageSha256, 'd' * 64);
      expect(result?.incremental?.sha256, 'e' * 64);
    },
  );

  test(
    'Test cannot complete a release missing any required platform',
    () async {
      for (final missing in requiredNames) {
        final catalog = release(
          legacyTest: true,
          edit: (group) {
            (group['artifacts'] as List).removeWhere(
              (item) => item['name'] == missing,
            );
          },
        );
        expect(await checkRelease(catalog, 'Oculum-Windows'), isNull);
      }
    },
  );

  final invalidReleases = <String, void Function(Map<String, dynamic>)>{
    'invalid artifacts list': (group) => group['artifacts'] = {},
    'duplicate package': (group) {
      final packages = group['artifacts'] as List;
      packages.add({...packages.first as Map<String, Object>, 'bytes': 234});
    },
    for (final first in [true, false])
      'wrong duplicate URL ${first ? 'first' : 'last'}': (group) {
        final packages = group['artifacts'] as List;
        packages.insert(first ? 0 : packages.length, {
          ...packages.first as Map<String, Object>,
          'url': '$runUrl/Oculum-Test-Windows.zip',
        });
      },
    'malformed digest': (group) =>
        group['artifacts'].first['sha256'] = '${'c' * 31}sha256:${'c' * 33}',
    'wrong edition URL': (group) =>
        group['artifacts'].first['url'] = '$runUrl/Oculum-Test-Windows.zip',
  };
  for (final invalid in invalidReleases.entries) {
    test('rejects a release with ${invalid.key}', () async {
      final catalog = release(legacyTest: true, edit: invalid.value);
      expect(await checkRelease(catalog, 'Oculum-Windows'), isNull);
    });
  }

  test(
    'Android updater keeps APK identity when the AAB download comes first',
    () async {
      final payload = jsonDecode(release()) as Map<String, dynamic>;
      final catalog =
          jsonDecode(
                (payload['body'] as String)
                    .split('<!-- OCULUM_DOWNLOADS:')
                    .last
                    .split(' -->')
                    .first,
              )
              as Map;
      final group = catalog['1'] as Map;
      (group['artifacts'] as List).insert(0, {
        'name': 'Oculum-Android-AAB',
        'bytes': 999,
        'sha256': 'sha256:${'d' * 64}',
        'url':
            'https://github.com/Mich369/Oculum/releases/download/oculum-build-123/Oculum-Android-AAB.zip',
      });
      payload['body'] = '<!-- OCULUM_DOWNLOADS:${jsonEncode(catalog)} -->';
      final client = MockClient(
        (request) async => http.Response(
          request.url.path.contains('/compare/')
              ? jsonEncode({'status': 'ahead'})
              : jsonEncode(payload),
          200,
        ),
      );
      addTearDown(client.close);
      final update = await oculumCheckAppUpdate(
        client,
        'Oculum-Android',
        currentCommit: old,
      );
      expect(update!.url, endsWith('/Oculum-Android.zip'));
      expect(update.bytes, 100);
      expect(update.commit, newer);
    },
  );
  test(
    'only a verified descendant is offered, and Test retains its edition',
    () async {
      final client = MockClient(
        (r) async => http.Response(
          r.url.path.contains('/compare/')
              ? jsonEncode({'status': 'ahead'})
              : release(legacyTest: true),
          200,
        ),
      );
      final result = await oculumCheckAppUpdate(
        client,
        'Oculum-Test-Windows',
        currentCommit: old,
      );
      expect(result!.url, contains('Oculum-Test-Windows.zip'));
      expect(result.commit, newer);
      expect(result.sha256.length, 64);
    },
  );
  test(
    'incremental manifest and runtime must match the Windows edition',
    () async {
      const base =
          'https://github.com/Mich369/Oculum/releases/download/oculum-build-123';
      final releaseJson = jsonDecode(release(legacyTest: true)) as Map;
      final catalog =
          jsonDecode(
                (releaseJson['body'] as String)
                    .split('OCULUM_DOWNLOADS:')
                    .last
                    .split(' -->')
                    .first,
              )
              as Map;
      final group = catalog['1'] as Map;
      (group['artifacts'] as List).addAll([
        for (final edition in ['Oculum-Windows', 'Oculum-Test-Windows'])
          {
            'name': '$edition-Folder',
            'bytes': 100,
            'sha256': 'sha256:${'c' * 64}',
            'url': '$base/$edition-Folder.zip',
          },
      ]);
      group['incremental'] = [
        {
          'artifact': 'Oculum-Test-Windows',
          'edition': 'test',
          'bytes': 8,
          'sha256': 'sha256:${'d' * 64}',
          'url': '$base/Oculum-Test-Windows-Incrementale.json',
        },
      ];
      releaseJson['body'] = '<!-- OCULUM_DOWNLOADS:${jsonEncode(catalog)} -->';
      final client = MockClient(
        (request) async => http.Response(
          request.url.path.contains('/compare/')
              ? '{"status":"ahead"}'
              : jsonEncode(releaseJson),
          200,
        ),
      );
      addTearDown(client.close);
      final testUpdate = await oculumCheckAppUpdate(
        client,
        'Oculum-Test-Windows',
        currentCommit: old,
      );
      final normal = await oculumCheckAppUpdate(
        client,
        'Oculum-Windows',
        currentCommit: old,
      );
      expect(testUpdate!.incremental!.edition, 'test');
      expect(testUpdate.incremental!.bytes, 8);
      expect(
        testUpdate.incremental!.packageUrl,
        '$base/Oculum-Test-Windows-Folder.zip',
      );
      expect(normal!.incremental, isNull);
      (group['incremental'] as List).single['url'] =
          '$base/Oculum-Windows-Incrementale.json';
      releaseJson['body'] = '<!-- OCULUM_DOWNLOADS:${jsonEncode(catalog)} -->';
      final fallback = await oculumCheckAppUpdate(
        client,
        'Oculum-Test-Windows',
        currentCommit: old,
      );
      expect(fallback!.url, '$base/Oculum-Test-Windows.zip');
      expect(fallback.incremental, isNull);
    },
  );
  test('Android increment requires its own verified APK ranges', () async {
    const base =
        'https://github.com/Mich369/Oculum/releases/download/oculum-build-123';
    final response = jsonDecode(release()) as Map;
    const marker = '<!-- OCULUM_DOWNLOADS:';
    final catalog =
        jsonDecode(
              (response['body'] as String)
                  .split(marker)
                  .last
                  .split(' -->')
                  .first,
            )
            as Map;
    final group = catalog['1'] as Map;
    final apk = <String, Object>{
      'url': '$base/Oculum-Android-Incrementale.apk',
      'bytes': 200,
      'sha256': 'sha256:${'e' * 64}',
    };
    group['incremental'] = [
      {
        'artifact': 'Oculum-Android',
        'edition': 'android',
        'bytes': 20,
        'sha256': 'sha256:${'f' * 64}',
        'url': '$base/Oculum-Android-Incrementale.json',
        'package': apk,
      },
    ];
    final client = MockClient(
      (request) async => http.Response(
        request.url.path.contains('/compare/')
            ? jsonEncode({'status': 'ahead'})
            : jsonEncode({
                'draft': false,
                'body': '$marker${jsonEncode(catalog)} -->',
              }),
        200,
      ),
    );
    addTearDown(client.close);
    Future<OculumAppUpdate?> check() =>
        oculumCheckAppUpdate(client, 'Oculum-Android', currentCommit: old);

    final update = await check();
    expect(update!.url, '$base/Oculum-Android.zip');
    expect(update.incremental!.edition, 'android');
    expect(update.incremental!.packageUrl, apk['url']);
    expect(update.incremental!.packageBytes, 200);
    expect(update.incremental!.packageSha256, 'e' * 64);

    apk['url'] = '$base/Oculum-Android-AAB.zip';
    final fallback = await check();
    expect(fallback!.url, '$base/Oculum-Android.zip');
    expect(fallback.incremental, isNull);
  });

  test(
    'historical index must belong to the installed commit and edition',
    () async {
      const filename = 'Oculum-Test-Windows-Incrementale.json';
      const url =
          'https://github.com/Mich369/Oculum/releases/download/oculum-build-20/$filename';
      var releaseCommit = old;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/runs')) {
          expect(request.url.queryParameters['head_sha'], old);
          return http.Response(
            jsonEncode({
              'workflow_runs': [
                {
                  'id': 20,
                  'head_sha': old,
                  'head_branch': 'main',
                  'conclusion': 'success',
                },
              ],
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'target_commitish': releaseCommit,
            'draft': false,
            'assets': [
              {
                'name': filename,
                'browser_download_url': url,
                'size': 42,
                'digest': 'sha256:${'e' * 64}',
                'state': 'uploaded',
              },
            ],
          }),
          200,
        );
      });
      addTearDown(client.close);
      expect(
        await oculumFindInstalledWindowsManifest(
          client,
          'test',
          currentCommit: old,
        ),
        (url: url, bytes: 42, sha256: 'e' * 64),
      );
      expect(
        await oculumFindInstalledWindowsManifest(
          client,
          'normal',
          currentCommit: old,
        ),
        isNull,
      );
      releaseCommit = newer;
      expect(
        await oculumFindInstalledWindowsManifest(
          client,
          'test',
          currentCommit: old,
        ),
        isNull,
      );
    },
  );
  for (final status in ['identical', 'behind', 'diverged']) {
    test('never replace when comparison is $status', () async {
      final client = MockClient(
        (r) async => http.Response(
          r.url.path.contains('/compare/')
              ? jsonEncode({'status': status})
              : release(),
          200,
        ),
      );
      expect(
        await oculumCheckAppUpdate(
          client,
          'Oculum-Windows',
          currentCommit: old,
        ),
        isNull,
      );
    });
  }
  test(
    'same published source still checks whether main has newer downloads',
    () async {
      var calls = 0;
      final client = MockClient((r) async {
        calls++;
        return http.Response(release(commit: old), 200);
      });
      expect(
        await oculumCheckAppUpdate(
          client,
          'Oculum-Windows',
          currentCommit: old,
        ),
        isNull,
      );
      expect(calls, 2);
    },
  );
  test(
    'does not report latest while main is ahead of published downloads',
    () async {
      const main = 'dddddddddddddddddddddddddddddddddddddddd';
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/branches/main')) {
          return http.Response(
            jsonEncode({
              'commit': {'sha': main},
            }),
            200,
          );
        }
        if (request.url.path.contains('/compare/')) {
          return http.Response(
            jsonEncode({
              'status': request.url.path.endsWith('$old...$main')
                  ? 'ahead'
                  : 'behind',
            }),
            200,
          );
        }
        return http.Response(release(), 200);
      });

      await expectLater(
        oculumCheckAppUpdate(client, 'Oculum-Windows', currentCommit: old),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('download verificati non sono ancora stati aggiornati'),
          ),
        ),
      );
    },
  );
  test('reject unknown identity and invalid hash', () async {
    final client = MockClient(
      (r) async => http.Response(
        r.url.path.contains('/compare/')
            ? jsonEncode({'status': 'ahead'})
            : release(hash: 'bad'),
        200,
      ),
    );
    expect(
      () => oculumCheckAppUpdate(client, 'Oculum-Windows', currentCommit: ''),
      throwsStateError,
    );
    expect(
      await oculumCheckAppUpdate(client, 'Oculum-Windows', currentCommit: old),
      isNull,
    );
  });
}
