part of 'local_engine_io.dart';

// Only touch paths inside the app's private support directory. The loader
// must see an exact set of regular files, never a link or optional plug-in.
void _permissions(String path, int mode) {
  if (!Platform.isLinux) return;
  final chmod = DynamicLibrary.process()
      .lookupFunction<
        Int32 Function(Pointer<Utf8>, Uint32),
        int Function(Pointer<Utf8>, int)
      >('chmod');
  final str = path.toNativeUtf8();
  try {
    if (chmod(str, mode) != 0) _fail('storage');
  } finally {
    malloc.free(str);
  }
}

Future<void> _only(
  FileSystemEntity entity,
  FileSystemEntityType expected, {
  bool orAbsent = false,
}) async {
  final type = await FileSystemEntity.type(entity.path, followLinks: false);
  if (type != expected &&
      !(orAbsent && type == FileSystemEntityType.notFound)) {
    _fail('integrity');
  }
}

Future<void> _privateDirectory(Directory d) async {
  await _only(d, FileSystemEntityType.directory, orAbsent: true);
  await d.create();
  await _only(d, FileSystemEntityType.directory);
  _permissions(d.path, 448); // 0700
}

Future<void> _exactNames(Directory dir, Set<String> names) async {
  final paths = {for (final name in names) _path(dir, name)};
  await for (final entity in dir.list(followLinks: false)) {
    if (entity is Link || !paths.remove(entity.path)) _fail('integrity');
  }
  if (paths.isNotEmpty) _fail('integrity');
}

Future<void> _recover(Directory root) async {
  final previous = Directory(_path(root, 'previous'));
  final live = Directory(_path(root, 'bundle'));
  await _only(previous, FileSystemEntityType.directory, orAbsent: true);
  await _only(live, FileSystemEntityType.directory, orAbsent: true);
  if (await previous.exists()) {
    if (await live.exists()) {
      await previous.delete(recursive: true);
    } else {
      await previous.rename(live.path);
    }
  }
  await for (final entity in root.list(followLinks: false)) {
    if (entity is Directory &&
        (entity.path.startsWith(_path(root, 'run.')) ||
            entity.path.startsWith(_path(root, 'install.')))) {
      await entity.delete(recursive: true);
    }
  }
}

Future<_Stamp> _stamp(File file, int bytes) async {
  await _only(file, FileSystemEntityType.file);
  final stat = await file.stat();
  if (stat.size != bytes) _fail('integrity');
  return (file.path, stat.size, stat.changed, stat.modified);
}

Future<_Stamp> _verify(
  _Operation op,
  File file,
  int bytes,
  String expected,
) async {
  op.check();
  final before = await _stamp(file, bytes);
  final hash = await sha256
      .bind(
        file.openRead().map((chunk) {
          op.check();
          return chunk;
        }),
      )
      .single;
  if (hash.toString() != expected || before != await _stamp(file, bytes)) {
    _fail('integrity');
  }
  op.check();
  return before;
}

bool localReviewRedirectAllowed(Uri target, {required bool model}) {
  const hf = {
    'huggingface.co',
    'cdn-lfs.huggingface.co',
    'cdn-lfs-us-1.hf.co',
    'cdn-lfs-eu-1.hf.co',
    'cas-bridge.xethub.hf.co',
    'us.aws.cdn.hf.co',
    'eu.aws.cdn.hf.co',
  };
  const git = {
    'github.com',
    'release-assets.githubusercontent.com',
    'objects.githubusercontent.com',
  };
  return target.scheme == 'https' &&
      target.port == 443 &&
      target.userInfo.isEmpty &&
      !target.hasFragment &&
      (model ? hf : git).contains(target.host);
}

Future<void> _download(
  _Operation op,
  String url,
  File file,
  int bytes,
  String expected,
  void Function(int received) report,
) async {
  var uri = Uri.parse(url);
  final model = uri.host == 'huggingface.co';
  const deadline = Duration(seconds: 45);
  for (var hop = 0; hop <= 4; hop++) {
    op.check();
    if (!localReviewRedirectAllowed(uri, model: model)) _fail('network');
    final client = op.client = HttpClient()
      ..autoUncompress = false
      ..connectionTimeout = const Duration(seconds: 20)
      ..findProxy = (_) => 'DIRECT';
    try {
      final request = await client.getUrl(uri).timeout(deadline);
      request.followRedirects = false;
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      final response = await request.close().timeout(deadline);
      if (response.isRedirect) {
        final location = response.headers.value(HttpHeaders.locationHeader);
        if (location == null) _fail('network');
        uri = uri.resolve(location);
        continue;
      }
      if (response.statusCode != 200) _fail('network');
      if (response.contentLength >= 0 && response.contentLength != bytes) {
        _fail('integrity');
      }
      final encoding = response.headers.value(
        HttpHeaders.contentEncodingHeader,
      );
      if (encoding != null && encoding != 'identity') _fail('integrity');
      await _receive(
        op,
        response.timeout(deadline),
        file,
        bytes,
        expected,
        report,
      );
      return;
    } on LocalReviewException {
      rethrow;
    } on TimeoutException {
      _fail('timeout');
    } on FileSystemException {
      _fail('storage');
    } catch (_) {
      op.check();
      _fail('network');
    } finally {
      op.client = null;
      client.close(force: true);
    }
  }
  _fail('network');
}

Future<void> _receive(
  _Operation op,
  Stream<List<int>> stream,
  File file,
  int bytes,
  String expected,
  void Function(int received) report,
) async {
  await file.create(exclusive: true);
  _permissions(file.path, 384);
  final handle = await file.open(mode: FileMode.writeOnly);
  var received = 0, last = 0;
  try {
    final hash = await sha256
        .bind(
          stream.asyncMap((chunk) async {
            op.check();
            received += chunk.length;
            if (received > bytes) _fail('integrity');
            await handle.writeFrom(chunk);
            if (received - last >= 524288 || received == bytes) {
              report(received);
              last = received;
            }
            return chunk;
          }),
        )
        .single;
    if (received != bytes || hash.toString() != expected) _fail('integrity');
    await handle.flush();
    op.check();
  } finally {
    await handle.close();
  }
}

Future<void> _extract(
  File archive,
  Directory cpu,
  LocalReviewManifest release,
) => Isolate.run(() => _unpack(archive.path, cpu.path, release));

void _unpack(String path, String destination, LocalReviewManifest release) {
  // The compressed archive is authenticated before opening it. Read only
  // literal members by name. No archive member controls a destination path.
  final input = File(path).readAsBytesSync();
  if (input.length != release.runnerBytes ||
      sha256.convert(input).toString() != release.runnerSha256) {
    _fail('integrity');
  }
  final archive = release.executable.endsWith('.exe')
      ? ZipDecoder().decodeBytes(input, verify: true)
      : TarDecoder().decodeBytes(
          GZipDecoder().decodeBytes(input, verify: true),
        );
  try {
    final cpu = Directory(destination);
    for (final entry in release.files.entries) {
      final spec = entry.value;
      final member = archive.findFile(spec.source);
      if (member == null ||
          !member.isFile ||
          member.isSymbolicLink ||
          member.size != spec.bytes ||
          !RegExp(r'^[a-zA-Z0-9._-]+$').hasMatch(entry.key) ||
          entry.key.startsWith('.')) {
        _fail('integrity');
      }
      final data = member.content;
      if (data.length != spec.bytes ||
          sha256.convert(data).toString() != spec.sha256) {
        _fail('integrity');
      }
      final out = File(_path(cpu, entry.key));
      out.createSync(exclusive: true);
      _permissions(out.path, entry.key == release.executable ? 448 : 384);
      out.writeAsBytesSync(data, flush: true);
    }
  } finally {
    archive.clearSync();
  }
}

// Test-only helpers, hidden from the public façade. Never connect to a host.
Future<void> localReviewWindowsFixture(File zip, Directory directory) async {
  await _privateDirectory(directory);
  await _extract(zip, directory, windowsReviewManifest);
  await _exactNames(directory, windowsReviewManifest.files.keys.toSet());
  for (final entry in windowsReviewManifest.files.entries) {
    await _verify(
      _Operation(installing: false),
      File(_path(directory, entry.key)),
      entry.value.bytes,
      entry.value.sha256,
    );
  }
}

Future<void> localReviewStreamFixture(
  Stream<List<int>> stream,
  File target,
  int length,
  String hash,
) => _receive(
  _Operation(installing: true),
  stream,
  target,
  length,
  hash,
  (_) {},
);

// RandomAccessFile.lock on Linux is per process. Two Flutter isolates from
// that process can both acquire it. Use a distinct open-description lock there.
Future<T> _withLock<T>(File fence, Future<T> Function() action) async {
  if (Platform.isLinux) {
    await fence.create();
    final libc = DynamicLibrary.process();
    final open = libc
        .lookupFunction<
          Int32 Function(Pointer<Utf8>, Int32),
          int Function(Pointer<Utf8>, int)
        >('open');
    final flock = libc
        .lookupFunction<Int32 Function(Int32, Int32), int Function(int, int)>(
          'flock',
        );
    final close = libc.lookupFunction<Int32 Function(Int32), int Function(int)>(
      'close',
    );
    final path = fence.path.toNativeUtf8();
    final int fd;
    try {
      fd = open(path, 0x80000 | 0x20000); // O_CLOEXEC | O_NOFOLLOW, read-only
    } finally {
      malloc.free(path);
    }
    if (fd < 0) _fail('storage');
    try {
      if (flock(fd, 2 | 4) != 0) _fail('busy'); // LOCK_EX | LOCK_NB
      return await action();
    } finally {
      close(fd);
    }
  }
  final lock = await fence.open(mode: FileMode.append);
  try {
    try {
      await lock.lock(FileLock.exclusive);
    } on FileSystemException {
      _fail('busy');
    }
    return await action();
  } finally {
    await lock.close();
  }
}
