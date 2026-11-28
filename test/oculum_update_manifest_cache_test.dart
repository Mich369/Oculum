import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/services/oculum_update_manifest_cache.dart';
import 'package:pointycastle/digests/sha256.dart';

String _sha(Uint8List bytes) => SHA256Digest()
    .process(bytes)
    .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
    .join();

void main() {
  late Directory root;
  final good = Uint8List.fromList(utf8.encode('{"commit":"test"}'));

  setUp(() async => root = await Directory.systemTemp.createTemp('manifest-'));
  tearDown(() async => root.delete(recursive: true));

  Future<Uint8List> read(Future<Uint8List> Function() download) =>
      oculumReadOrFetchUpdateManifest(
        privateRoot: root,
        slot: 'android-target',
        bytes: good.length,
        sha256: _sha(good),
        fetch: download,
      );

  test('checks a published index once and reuses it without network', () async {
    var requests = 0;
    Future<Uint8List> fetch() async {
      requests++;
      return good;
    }

    expect(await read(fetch), good);
    expect(await read(fetch), good);
    expect(requests, 1);
  });

  test(
    'rejects an invalid download and recovers from a bad cached copy',
    () async {
      final file = File(
        '${root.path}/oculum-update-manifests/android-target.json',
      );
      final bad = Uint8List(good.length);
      await expectLater(read(() async => bad), throwsFormatException);
      expect(await file.exists(), isFalse);
      await file.writeAsBytes(bad);
      expect(await read(() async => good), good);
      expect(await file.readAsBytes(), good);
    },
  );
}
