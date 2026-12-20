import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:ffi/ffi.dart';

import 'local_engine_manifest.dart';
import 'local_engine_support_cli.dart'
    if (dart.library.ui) 'local_engine_support.dart';

part 'local_engine_files.dart';

typedef LocalReviewProgress = void Function(int received, int total);
typedef LocalReviewImport = Future<void> Function(String source, File target);
typedef _Stamp = (String, int, DateTime, DateTime);

const _modelName = 'Qwen3.5-2B-Q4_K_M.gguf';
const _rootName = 'oculum-review-qwen35-b13548';
final _separator = Platform.pathSeparator;

String _path(Directory d, String name) => '${d.path}$_separator$name';
Never _fail(String code) => throw LocalReviewException(code);

final class _Operation {
  _Operation({required this.installing});
  final bool installing;
  String? failure;
  HttpClient? client;
  Process? process;
  void abort(String code) {
    failure ??= code;
    client?.close(force: true);
    process?.kill(ProcessSignal.sigkill);
  }

  void check() {
    if (failure case final String code) _fail(code);
  }
}

// Not exported through local_engine.dart. Tests replace storage and acquisition
// only. They cannot change any hashes, execution arguments or trusted paths.
LocalReviewEngine localReviewFixture(
  Directory directory, {
  required LocalReviewImport importFile,
  Duration? timeout,
}) => LocalReviewEngine._(directory, importFile, timeout);

final class LocalReviewEngine {
  LocalReviewEngine({bool networkAllowed = false})
    : this._(null, null, null, networkAllowed: networkAllowed);
  LocalReviewEngine._(
    this._fixture,
    this._import,
    this._testTimeout, {
    bool networkAllowed = false,
  }) : _online = networkAllowed;

  final Directory? _fixture;
  final LocalReviewImport? _import;
  final Duration? _testTimeout;
  static final _active = <String>{};
  bool _online;
  _Stamp? _verifiedModel;
  _Operation? _operation;

  LocalReviewManifest? get manifest => switch (Abi.current()) {
    Abi.linuxX64 => linuxReviewManifest,
    Abi.windowsX64 => windowsReviewManifest,
    _ => null,
  };
  bool get supported => manifest != null;
  bool get networkAllowed => _online;
  set networkAllowed(bool value) {
    _online = value;
    if (!value && _operation?.installing == true) _operation?.abort('offline');
  }

  void cancel() => _operation?.abort('cancelled');

  Future<T> _locked<T>(
    Future<T> Function(_Operation, Directory, LocalReviewManifest) action, {
    bool installing = false,
  }) async {
    final release = manifest;
    if (release == null) _fail('unsupported');
    if (_operation != null) _fail('busy');
    final op = _operation = _Operation(installing: installing);
    try {
      final base = _fixture ?? await localReviewSupport();
      final root = Directory(_path(base.absolute, _rootName));
      if (!_active.add(root.path)) _fail('busy');
      try {
        await _privateDirectory(root);
        final fence = File(_path(root, 'lock'));
        await _only(fence, FileSystemEntityType.file, orAbsent: true);
        return await _withLock(fence, () async {
          op.check();
          await _recover(root);
          return await action(op, root, release);
        });
      } finally {
        _active.remove(root.path);
      }
    } on LocalReviewException {
      op.check();
      rethrow;
    } catch (_) {
      op.check();
      _fail('storage');
    } finally {
      op.client?.close(force: true);
      _operation = null;
    }
  }

  Future<void> _validate(
    _Operation op,
    Directory bundle,
    LocalReviewManifest release,
  ) async {
    await _only(bundle, FileSystemEntityType.directory);
    await _exactNames(bundle, {_modelName, 'cpu'});
    final model = File(_path(bundle, _modelName));
    final cpu = Directory(_path(bundle, 'cpu'));
    final stamp = await _stamp(model, release.modelBytes);
    if (_verifiedModel != stamp) {
      await _verify(op, model, release.modelBytes, release.modelSha256);
      _verifiedModel = stamp;
    }
    await _only(cpu, FileSystemEntityType.directory);
    await _exactNames(cpu, release.files.keys.toSet());
    final checked = <File, _Stamp>{};
    for (final entry in release.files.entries) {
      final spec = entry.value;
      final file = File(_path(cpu, entry.key));
      checked[file] = await _verify(op, file, spec.bytes, spec.sha256);
    }
    // A component checked early cannot change while the remaining files
    // are being hashed. The selected executable must still be executable.
    for (final entry in checked.entries) {
      if (await _stamp(entry.key, entry.value.$2) != entry.value) {
        _fail('integrity');
      }
    }
    if (Platform.isLinux) {
      final executable = await File(_path(cpu, release.executable)).stat();
      if ((executable.mode & 0x40) == 0) _fail('integrity');
    }
    if (await _stamp(model, release.modelBytes) != stamp) _fail('integrity');
    await _exactNames(cpu, release.files.keys.toSet());
    op.check();
  }

  Future<bool> isReady() async {
    if (!supported) return false;
    try {
      return await _locked((op, root, release) async {
        final bundle = Directory(_path(root, 'bundle'));
        if (!await bundle.exists()) return false;
        await _validate(op, bundle, release);
        return true;
      });
    } on LocalReviewException catch (error) {
      if (const {'busy', 'cancelled'}.contains(error.code)) rethrow;
      return false;
    }
  }

  Future<void> install({
    bool confirmed = false,
    LocalReviewProgress? progress,
  }) async {
    if (!confirmed) _fail('consent');
    if (!_online) _fail('offline');
    return _locked((op, root, release) async {
      final staging = await root.createTemp('install.');
      final bundle = Directory(_path(staging, 'ready'));
      final cpu = Directory(_path(bundle, 'cpu'));
      final archive = File(_path(staging, 'runner.archive'));
      final model = File(_path(bundle, _modelName));
      final timer = Timer(
        const Duration(minutes: 45),
        () => op.abort('timeout'),
      );
      try {
        await _privateDirectory(bundle);
        await _privateDirectory(cpu);
        var base = 0;
        void report(int current) {
          progress?.call(base + current, release.downloadBytes);
          op.check();
        }

        Future<void> obtain(
          String url,
          File file,
          int bytes,
          String hash,
        ) async {
          op.check();
          if (!_online) _fail('offline');
          final fixture = _import;
          if (fixture == null) {
            await _download(op, url, file, bytes, hash, report);
          } else {
            await fixture(url, file);
            await _verify(op, file, bytes, hash);
            report(bytes);
          }
          base += bytes;
        }

        report(0);
        await obtain(
          release.runnerUrl,
          archive,
          release.runnerBytes,
          release.runnerSha256,
        );
        await _extract(archive, cpu, release);
        op.check();
        await archive.delete();
        await obtain(
          release.modelUrl,
          model,
          release.modelBytes,
          release.modelSha256,
        );
        // Acquisition already hashed the complete model. Fingerprint its exact
        // file here and avoid a second 1.28 GB read just before atomic promotion.
        _verifiedModel = await _stamp(model, release.modelBytes);
        await _validate(op, bundle, release);
        final live = Directory(_path(root, 'bundle'));
        final previous = Directory(_path(root, 'previous'));
        await _only(live, FileSystemEntityType.directory, orAbsent: true);
        op.check();
        if (await live.exists()) await live.rename(previous.path);
        try {
          op.check();
          await bundle.rename(live.path);
        } catch (_) {
          if (await previous.exists()) await previous.rename(live.path);
          rethrow;
        }
        _verifiedModel = await _stamp(
          File(_path(live, _modelName)),
          release.modelBytes,
        );
        if (await previous.exists()) await previous.delete(recursive: true);
      } finally {
        timer.cancel();
        if (await staging.exists()) await staging.delete(recursive: true);
      }
    }, installing: true);
  }

  Future<void> uninstall() => _locked((op, root, release) async {
    final bundle = Directory(_path(root, 'bundle'));
    await _only(bundle, FileSystemEntityType.directory, orAbsent: true);
    op.check();
    _verifiedModel = null;
    if (await bundle.exists()) await bundle.delete(recursive: true);
  });

  Future<String> complete({
    required String prompt,
    required String grammar,
    int maxTokens = 128,
  }) async {
    if (prompt.trim().isEmpty ||
        prompt.contains('\x00') ||
        utf8.encode(prompt).length > 12000 ||
        grammar.contains('\x00') ||
        !RegExp(r'^root\s*::=', multiLine: true).hasMatch(grammar) ||
        utf8.encode(grammar).length > 8192 ||
        maxTokens < 1 ||
        maxTokens > 512) {
      _fail('input');
    }
    return _locked((op, root, release) async {
      final bundle = Directory(_path(root, 'bundle'));
      if (!await bundle.exists()) _fail('missing');
      await _validate(op, bundle, release);
      final cpu = Directory(_path(bundle, 'cpu'));
      final temp = await root.createTemp('run.');
      final input = File(_path(temp, 'input.txt'));
      try {
        await input.create(exclusive: true);
        _permissions(input.path, 384); // 0600
        await input.writeAsString(prompt, flush: true);
        op.check();
        final args = [
          '-m',
          _path(bundle, _modelName),
          '--offline',
          '-no-cnv',
          '--no-display-prompt',
          '--no-warmup',
          '-f',
          input.path,
          '--no-escape',
          '-n',
          '$maxTokens',
          '-c',
          '${utf8.encode(prompt).length + maxTokens <= 1536 ? 1536 : 4096}',
          '-t',
          '3',
          '-tb',
          '3',
          '--temp',
          '0',
          '--seed',
          '13',
          '--grammar',
          grammar,
        ];
        return await _run(op, _path(cpu, release.executable), args, temp);
      } finally {
        if (await temp.exists()) await temp.delete(recursive: true);
      }
    });
  }

  Future<String> _run(
    _Operation op,
    String executable,
    List<String> args,
    Directory temp,
  ) async {
    final env = <String, String>{
      for (final key in [
        'HOME',
        'TMPDIR',
        'TMP',
        'TEMP',
        'USERPROFILE',
        'APPDATA',
        'LOCALAPPDATA',
        'XDG_CACHE_HOME',
      ])
        key: temp.path,
      if (Platform.isWindows) 'SystemRoot': Platform.environment['SystemRoot']!,
      if (Platform.isWindows)
        'PATH': '${Platform.environment['SystemRoot']}\\System32',
      if (!Platform.isWindows) 'LANG': 'C.UTF-8',
      'HF_HUB_OFFLINE': '1',
      'NO_COLOR': '1',
    };
    final timer = Timer(
      _testTimeout ?? const Duration(minutes: 2),
      () => op.abort('timeout'),
    );
    try {
      final child = op.process = await Process.start(
        executable,
        args,
        workingDirectory: temp.path,
        environment: env,
        includeParentEnvironment: false,
        runInShell: false,
      );
      if (op.failure != null) child.kill(ProcessSignal.sigkill);
      final out = BytesBuilder(copy: false);
      final job = child.stdout.forEach((bytes) {
        if (out.length + bytes.length > 65536) {
          op.abort('runtime');
        } else {
          out.add(bytes);
        }
      });
      final log = child.stderr.drain<void>();
      final exit = child.exitCode;
      await Future.wait<void>([
        job,
        log,
        child.stdin.close(),
        exit.then<void>((_) {}),
      ]);
      op.process = null;
      op.check();
      if (await exit != 0) _fail('runtime');
      final answer = utf8
          .decode(out.takeBytes())
          .replaceFirst(RegExp(r'\[end of text\]\s*$'), '')
          .trim();
      if (answer.isEmpty) _fail('runtime');
      return answer;
    } catch (_) {
      op.check();
      _fail('runtime');
    } finally {
      timer.cancel();
      final running = op.process;
      if (running != null) {
        running.kill(ProcessSignal.sigkill);
        await running.exitCode;
        op.process = null;
      }
    }
  }
}
