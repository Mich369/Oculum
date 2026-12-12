import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:oculum/services/oculum_download_artifacts.dart';

void main() {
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
          {
            'name': 'Oculum-Android',
            'bytes': 123,
            'url': 'https://malicious.example/download',
          },
          {
            'name': 'Oculum-Android',
            'bytes': 123,
            'url':
                'https://github.com/Mich369/Oculum/releases/download/oculum-build-123/Oculum-Android.aab',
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
