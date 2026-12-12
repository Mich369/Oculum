import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/services/oculum_call_server.dart';
import 'package:oculum/services/oculum_local_calls.dart';

class _Assets extends CachingAssetBundle {
  final loads = <String>[];
  @override
  Future<ByteData> load(String key) async {
    loads.add(key);
    return ByteData.sublistView(await File(key).readAsBytes());
  }
}

void main() {
  test(
    'Windows loads only the four call assets and reuses the active session',
    () async {
      final urls = <Uri>[];
      final assets = _Assets();
      final calls = OculumLocalCalls(
        assets: assets,
        launch: (uri) async {
          urls.add(uri);
          return urls.length != 2;
        },
      );
      addTearDown(calls.dispose);
      final client = HttpClient()..findProxy = (_) => 'DIRECT';
      addTearDown(() => client.close(force: true));
      expect(calls.running, isFalse);
      expect(assets.loads, isEmpty);
      await Future.wait([calls.open(), calls.open()]);
      expect(calls.running, isTrue);
      expect(calls.failed, isFalse);
      final origin = urls.single;
      expect(origin.host, '127.0.0.1');
      expect(origin.scheme, 'http');
      expect(
        assets.loads,
        CallServer.assetNames.map((name) => 'tools/oculum_calls/$name'),
      );
      for (final name in CallServer.assetNames) {
        final req = await client.getUrl(
          origin.resolve(name == 'index.html' ? '/' : '/$name'),
        );
        final res = await req.close();
        expect(res.statusCode, 200);
        expect(
          await res.transform(utf8.decoder).join(),
          await File('tools/oculum_calls/$name').readAsString(),
        );
      }
      await calls.open();
      expect(calls.failed, isTrue);
      expect(
        calls.running,
        isTrue,
        reason: 'Protect the first browser when a second launch fails.',
      );
      await calls.open();
      expect(calls.failed, isFalse);
      expect(urls, [origin, origin, origin]);
      expect(assets.loads, hasLength(4));
      final ws = await WebSocket.connect(
        'ws://${origin.authority}/socket',
        headers: {'Origin': origin.origin},
      );
      final closed = ws.drain<void>();
      await calls.stop();
      await closed.timeout(const Duration(seconds: 5));
      expect(calls.running, isFalse);
      expect(calls.busy, isFalse);
      await expectLater(
        Socket.connect(origin.host, origin.port),
        throwsA(isA<SocketException>()),
      );
    },
  );

  test('Failed initial browser launch closes the preview', () async {
    late Uri uri;
    final calls = OculumLocalCalls(
      assets: _Assets(),
      launch: (url) async {
        uri = url;
        return false;
      },
    );
    addTearDown(calls.dispose);
    await calls.open();
    expect(calls.failed, isTrue);
    expect(calls.running || calls.busy, isFalse);
    await expectLater(
      Socket.connect(uri.host, uri.port),
      throwsA(isA<SocketException>()),
    );
  });

  test(
    'Disposing during loading never launches a window or leaves a listener',
    () async {
      final urls = <Uri>[];
      final calls = OculumLocalCalls(
        assets: _Assets(),
        launch: (uri) async {
          urls.add(uri);
          return true;
        },
      );
      final opening = calls.open();
      calls.dispose();
      await opening;
      expect(calls.running, isFalse);
      expect(urls, isEmpty);
    },
  );
}
