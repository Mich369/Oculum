@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:test/test.dart';
import 'package:oculum/review/local_engine.dart' show LocalReviewException;
import 'package:oculum/review/local_engine_io.dart'
    show
        LocalReviewEngine,
        localReviewFixture,
        localReviewRedirectAllowed,
        localReviewStreamFixture;
import 'package:oculum/review/local_engine_manifest.dart'
    show linuxReviewManifest, windowsReviewManifest;
import 'package:oculum/review/local_engine_stub.dart' as web;

Matcher _error(String code) =>
    throwsA(isA<LocalReviewException>().having((e) => e.code, 'code', code));

Future<String?> _otherInstance(Directory storage) => Isolate.run(() async {
  final worker = localReviewFixture(
    storage,
    importFile: (_, _) async => fail('nessuna rete'),
  );
  try {
    await worker.uninstall();
    return null;
  } on LocalReviewException catch (error) {
    return error.code;
  }
});

void main() {
  test('Meta-dati, dimensioni, origini bloccate e percorsi letterali', () {
    expect(LocalReviewEngine().networkAllowed, isFalse);
    for (final release in [windowsReviewManifest, linuxReviewManifest]) {
      final download = release == windowsReviewManifest
          ? 1308566864
          : 1305638906;
      final installed = release == windowsReviewManifest
          ? 1318451229
          : 1317560454;
      expect(release.downloadBytes, download);
      expect(release.installedBytes, installed);
      expect(
        localReviewRedirectAllowed(Uri.parse(release.modelUrl), model: true),
        isTrue,
      );
      expect(
        localReviewRedirectAllowed(Uri.parse(release.runnerUrl), model: false),
        isTrue,
      );
      expect(release.files, contains(release.executable));
      expect(release.modelUrl, endsWith('/Qwen3.5-2B-Q4_K_M.gguf'));
      expect(release.runnerUrl, contains('/b13548/'));
      for (final entry in release.files.entries) {
        expect(entry.key, matches(r'^[a-zA-Z0-9][a-zA-Z0-9._-]+$'));
        expect(entry.key, isNot(contains('server')));
        expect(entry.value.sha256, matches(r'^[0-9a-f]{64}$'));
        expect(entry.value.bytes, greaterThan(0));
      }
    }
  });
  test(
    'Redirect HTTPS ammessi solo fra i domini dedicati di ciascuna fonte',
    () {
      for (final uri in [
        'http://github.com/x',
        'https://github.com.bad.invalid/x',
        'https://github.com@bad.invalid/x',
        'https://user@github.com',
        'https://github.com:444/x',
        'file:///invalid/review-model.gguf',
        'https://github.com/#x',
        'https://ignored.invalid',
        'https://bad.hf.co/x',
        'http://huggingface.co/x',
      ]) {
        for (final model in [true, false]) {
          expect(
            localReviewRedirectAllowed(Uri.parse(uri), model: model),
            isFalse,
            reason: uri,
          );
        }
      }
      for (final pair in [
        ('release-assets.githubusercontent.com', false),
        ('cas-bridge.xethub.hf.co', true),
      ]) {
        final uri = Uri.https(pair.$1, '/x');
        expect(localReviewRedirectAllowed(uri, model: pair.$2), isTrue);
        expect(localReviewRedirectAllowed(uri, model: !pair.$2), isFalse);
      }
    },
  );
  test('Piattaforme escluse, nessun accesso al filesystem', () async {
    final engine = web.LocalReviewEngine(networkAllowed: true);
    expect(engine.supported, isFalse);
    expect(engine.manifest, isNull);
    expect(await engine.isReady(), isFalse);
    await expectLater(engine.install(confirmed: true), _error('unsupported'));
    await expectLater(
      engine.complete(prompt: 'x', grammar: 'root ::= [X]'),
      _error('unsupported'),
    );
    await expectLater(engine.uninstall(), _error('unsupported'));
    engine.cancel();
  });
  group('Dati sintetici', () {
    late Directory base;
    late LocalReviewEngine engine;
    var contacts = 0;
    setUp(() async {
      contacts = 0;
      base = await Directory.systemTemp.createTemp('oculum-local.');
      engine = localReviewFixture(
        base,
        importFile: (url, file) async {
          contacts++;
          await file.writeAsString('file errato');
        },
      );
    });
    tearDown(() async {
      await base.delete(recursive: true);
    });
    test('Ricezione a blocchi, SHA e limite di dimensione', () async {
      const digest =
          'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad';
      final dst = File('${base.path}/data');
      Future<void> run(String s) => localReviewStreamFixture(
        Stream.fromIterable([utf8.encode('a'), utf8.encode(s)]),
        dst,
        3,
        digest,
      );
      await run('bc');
      expect(await dst.readAsString(), 'abc');
      for (final invalid in ['bd', 'b', 'bcd']) {
        await dst.delete();
        await expectLater(run(invalid), _error('integrity'));
        expect(await dst.length(), lessThanOrEqualTo(3));
      }
    });
    test(
      'Conferma e rete sono richieste anche quando non è installato',
      () async {
        await expectLater(engine.install(), _error('consent'));
        await expectLater(engine.install(confirmed: true), _error('offline'));
        engine.networkAllowed = true;
        await expectLater(engine.install(), _error('consent'));
        expect(contacts, 0);
        expect(base.listSync(), isEmpty);
        expect(await engine.isReady(), isFalse);
        await expectLater(
          engine.complete(prompt: 'esempio', grammar: 'root ::= [D]'),
          _error('missing'),
        );
      },
    );
    test(
      'Annullamento e disabilitazione rete fermano l’acquisizione',
      () async {
        engine.networkAllowed = true;
        await expectLater(
          engine.install(confirmed: true, progress: (_, _) => engine.cancel()),
          _error('cancelled'),
        );
        await expectLater(
          engine.install(
            confirmed: true,
            progress: (_, _) => engine.networkAllowed = false,
          ),
          _error('offline'),
        );
        expect(contacts, 0);
        expect(base.listSync(recursive: true).whereType<File>().length, 1);
      },
    );
    test(
      'Input non valido non produce file né errori con testo personale',
      () async {
        for (final (text, grammar, n) in [
          ('', 'root ::= [X]', 10),
          ('segreto', '', 10),
          ('segreto', 'root ::= [X]', 0),
          ('x' * 12001, 'root ::= [X]', 1),
          ('segreto', 'root ::= [X]', 513),
          ('segreto', 'root ::= [X]\x00', 2),
        ]) {
          await expectLater(
            engine.complete(prompt: text, grammar: grammar, maxTokens: n),
            _error('input'),
          );
        }
        expect(base.listSync(), isEmpty);
        expect(contacts, 0);
        expect(
          const LocalReviewException('input').toString(),
          isNot(contains('segreto')),
        );
      },
    );
    test(
      'Ripristino dopo interruzione, vecchia copia conservata se il nuovo file non è autentico',
      () async {
        await engine.isReady();
        final root = base.listSync().whereType<Directory>().single;
        final previous = await Directory('${root.path}/previous').create();
        await File('${previous.path}/sentinella').writeAsString('originale');
        for (final prefix in ['run.', 'install.']) {
          final stale = await root.createTemp(prefix);
          await File('${stale.path}/input.txt').writeAsString('fittizio');
        }
        engine.networkAllowed = true;
        await expectLater(engine.install(confirmed: true), _error('integrity'));
        expect(contacts, 1);
        expect(
          await File('${root.path}/bundle/sentinella').readAsString(),
          'originale',
        );
        expect(root.listSync().whereType<Directory>().length, 1);
        await engine.uninstall();
        expect(root.listSync().whereType<Directory>(), isEmpty);
      },
    );
    test('Accodamenti simultanei respinti per tutte le istanze', () async {
      final arrived = Completer<void>();
      final unblock = Completer<void>();
      final other = localReviewFixture(
        base,
        importFile: (_, _) async {
          arrived.complete();
          await unblock.future;
        },
      )..networkAllowed = true;
      final installing = expectLater(
        other.install(confirmed: true),
        _error('cancelled'),
      );
      await arrived.future;
      final otherCode = await _otherInstance(base);
      await expectLater(engine.uninstall(), _error('busy'));
      await expectLater(other.uninstall(), _error('busy'));
      other.cancel();
      unblock.complete();
      await installing;
      expect(otherCode, 'busy');
    });
    test(
      'Il percorso di installazione non può essere un collegamento',
      () async {
        await engine.isReady();
        final root = base.listSync().whereType<Directory>().single;
        final sentinel = await Directory('${base.path}/altro').create();
        final content = await File(
          '${sentinel.path}/originale',
        ).writeAsString('preserva');
        await Link('${root.path}/bundle').create(sentinel.path);
        expect(await engine.isReady(), isFalse);
        await expectLater(engine.uninstall(), _error('integrity'));
        expect(await content.readAsString(), 'preserva');
      },
      skip: !Platform.isLinux,
    );
  }, skip: !LocalReviewEngine().supported);
}
