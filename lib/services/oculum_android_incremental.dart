import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:pointycastle/digests/sha256.dart';

const _maxSegment = 2 * 1024 * 1024;
const _maxInlineSegment = 16 * 1024;
const _maxInlineTotal = 4 * 1024 * 1024;
const _maxManifest = 32 * 1024 * 1024;
const _maxSegments = 200000;
const _zip32Limit = 0xffffffff;
const _packageId = 'com.mich.oculum';
const _maxParallel = 4;
const _maxBlockCacheBytes = 512 * 1024 * 1024;
final _sha256 = RegExp(r'^[0-9a-f]{64}$');
final _commit = RegExp(r'^[0-9a-f]{40}$');
final _unsafeMemberCharacter = RegExp(r'[\\:\x00-\x1f\x7f]');

typedef _Segment = ({
  int offset,
  int bytes,
  String sha256,
  String? member,
  int? relativeOffset,
  Uint8List? inline,
});
typedef _Member = ({int start, int size});
typedef _BlockKey = ({String sha256, int bytes});

enum _SegmentSource { inline, installed, cached, previous, network }

typedef _SegmentRead = ({_SegmentSource source, int offset});

_BlockKey _blockKey(_Segment segment) =>
    (sha256: segment.sha256, bytes: segment.bytes);

String _hex(Uint8List value) =>
    value.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();

String _digest(Uint8List value) => _hex(SHA256Digest().process(value));

Future<String> _fileDigest(File file) async {
  final digest = SHA256Digest();
  await for (final chunk in file.openRead()) {
    final bytes = chunk is Uint8List ? chunk : Uint8List.fromList(chunk);
    digest.update(bytes, 0, bytes.length);
  }
  final result = Uint8List(digest.digestSize);
  digest.doFinal(result, 0);
  return _hex(result);
}

bool _validMemberName(String name) =>
    name.length <= 4096 &&
    !_unsafeMemberCharacter.hasMatch(name) &&
    !name.split('/').any((part) => part.isEmpty || part == '.' || part == '..');

({int versionCode, List<_Segment> segments}) _decodeManifest(
  Uint8List manifestBytes, {
  required String manifestSha256,
  required String commit,
  required int runId,
  required Uri apkUrl,
  required int apkBytes,
  required String apkSha256,
}) {
  final publishedUrl = Uri.https(
    'github.com',
    '/Mich369/Oculum/releases/download/oculum-build-$runId/'
        'Oculum-Android-Incrementale.apk',
  );
  if (manifestBytes.isEmpty ||
      manifestBytes.length > _maxManifest ||
      !_sha256.hasMatch(manifestSha256) ||
      _digest(manifestBytes) != manifestSha256 ||
      !_commit.hasMatch(commit) ||
      runId < 1 ||
      apkUrl != publishedUrl ||
      apkBytes < 22 ||
      apkBytes >= _zip32Limit ||
      !_sha256.hasMatch(apkSha256)) {
    throw const FormatException(
      'Invalid Android release metadata or manifest digest.',
    );
  }
  final document = jsonDecode(utf8.decode(manifestBytes));
  if (document is! Map<String, dynamic> ||
      document['schemaVersion'] is! int ||
      document['schemaVersion'] != 1 ||
      document['platform'] != 'android' ||
      document['commit'] != commit ||
      document['runId'] is! int ||
      document['runId'] != runId ||
      document['packageId'] != _packageId) {
    throw const FormatException(
      'Android manifest does not match the approved release.',
    );
  }
  final version = document['androidVersionCode'];
  final apk = document['apk'];
  final rows = document['segments'];
  if (version is! int ||
      version < 1 ||
      version > 0x7fffffff ||
      apk is! Map<String, dynamic> ||
      apk['url'] != publishedUrl.toString() ||
      apk['bytes'] is! int ||
      apk['bytes'] != apkBytes ||
      apk['sha256'] != apkSha256 ||
      rows is! List ||
      rows.isEmpty ||
      rows.length > _maxSegments) {
    throw const FormatException('Invalid Android APK or segment metadata.');
  }
  final segments = <_Segment>[];
  var nextOffset = 0;
  var inlineTotal = 0;
  for (final row in rows) {
    if (row is! Map<String, dynamic>) {
      throw const FormatException('Invalid Android APK segment.');
    }
    final offset = row['offset'];
    final bytes = row['bytes'];
    final hash = row['sha256'];
    final member = row['member'];
    final relative = row['relativeOffset'];
    final hasMember = row.containsKey('member');
    if (offset is! int ||
        offset != nextOffset ||
        bytes is! int ||
        bytes < 1 ||
        bytes > _maxSegment ||
        bytes > apkBytes - nextOffset ||
        hash is! String ||
        !_sha256.hasMatch(hash) ||
        hasMember != row.containsKey('relativeOffset') ||
        (hasMember &&
            (member is! String ||
                !_validMemberName(member) ||
                relative is! int ||
                relative < 0 ||
                relative > apkBytes - bytes))) {
      throw const FormatException(
        'Android APK segments must cover the asset exactly.',
      );
    }
    Uint8List? inline;
    if (row.containsKey('inline')) {
      final encoded = row['inline'];
      if (hasMember ||
          bytes > _maxInlineSegment ||
          inlineTotal + bytes > _maxInlineTotal ||
          encoded is! String ||
          encoded.length != ((bytes + 2) ~/ 3) * 4) {
        throw const FormatException('Invalid inline Android APK segment.');
      }
      inline = base64Decode(encoded);
      if (inline.length != bytes ||
          base64Encode(inline) != encoded ||
          _digest(inline) != hash) {
        throw const FormatException(
          'Inline Android APK segment did not match its encoding or SHA-256.',
        );
      }
      inlineTotal += bytes;
    }
    segments.add((
      offset: offset,
      bytes: bytes,
      sha256: hash,
      member: member as String?,
      relativeOffset: relative as int?,
      inline: inline,
    ));
    nextOffset += bytes;
  }
  if (nextOffset != apkBytes) {
    throw const FormatException(
      'Android APK segments leave an uncovered range.',
    );
  }
  return (versionCode: version, segments: List.unmodifiable(segments));
}

Future<Uint8List> _readExact(
  RandomAccessFile file,
  int offset,
  int count,
) async {
  await file.setPosition(offset);
  final bytes = await file.read(count);
  if (bytes.length != count) {
    throw const FormatException('Truncated APK range.');
  }
  return bytes;
}

int _u16(ByteData bytes, int offset) => bytes.getUint16(offset, Endian.little);
int _u32(ByteData bytes, int offset) => bytes.getUint32(offset, Endian.little);

Future<Map<String, _Member>> _zipMembers(
  RandomAccessFile file,
  Set<String> wanted,
) async {
  final size = await file.length();
  if (size < 22 || size >= _zip32Limit) {
    throw const FormatException('Unsupported installed ZIP32 APK.');
  }
  final tailLength = size < 65557 ? size : 65557;
  final tail = ByteData.sublistView(
    await _readExact(file, size - tailLength, tailLength),
  );
  var end = tailLength - 22;
  while (end >= 0 &&
      (_u32(tail, end) != 0x06054b50 ||
          end + 22 + _u16(tail, end + 20) != tailLength)) {
    end--;
  }
  if (end < 0 || _u16(tail, end + 4) != 0 || _u16(tail, end + 6) != 0) {
    throw const FormatException('Missing single-disk APK directory.');
  }
  final count = _u16(tail, end + 10);
  final centralSize = _u32(tail, end + 12);
  final centralStart = _u32(tail, end + 16);
  final centralEnd = size - tailLength + end;
  if (count == 0xffff ||
      count != _u16(tail, end + 8) ||
      centralStart + centralSize != centralEnd ||
      centralSize < count * 46) {
    throw const FormatException(
      'Invalid or unsupported APK central directory.',
    );
  }

  final members = <String, _Member>{};
  final seen = <String>{};
  var cursor = centralStart;
  for (var entry = 0; entry < count; entry++) {
    if (cursor + 46 > centralEnd) {
      throw const FormatException('Truncated APK central header.');
    }
    final central = ByteData.sublistView(await _readExact(file, cursor, 46));
    final nameLength = _u16(central, 28);
    final nameOffset = cursor + 46;
    cursor = nameOffset + nameLength + _u16(central, 30) + _u16(central, 32);
    if (_u32(central, 0) != 0x02014b50 || cursor > centralEnd) {
      throw const FormatException('Invalid APK central entry.');
    }
    if (nameLength == 0 || nameLength > 4096) continue;
    final nameBytes = await _readExact(file, nameOffset, nameLength);
    final name = utf8.decode(nameBytes, allowMalformed: true);
    if (name.contains('\uFFFD') || !wanted.contains(name)) continue;
    if (!seen.add(name)) {
      members.remove(name);
      continue;
    }

    final flags = _u16(central, 8);
    final method = _u16(central, 10);
    final compressed = _u32(central, 20);
    final local = _u32(central, 42);
    if (_u16(central, 34) != 0 ||
        flags & 0x2041 != 0 ||
        (method != 0 && method != 8) ||
        compressed == 0 ||
        compressed == _zip32Limit ||
        local + 30 > centralStart) {
      continue;
    }
    final header = ByteData.sublistView(await _readExact(file, local, 30));
    final start = local + 30 + _u16(header, 26) + _u16(header, 28);
    if (_u32(header, 0) != 0x04034b50 ||
        _u16(header, 6) != flags ||
        _u16(header, 8) != method ||
        _u16(header, 26) != nameLength ||
        start + compressed > centralStart) {
      continue;
    }
    final actualName = await _readExact(file, local + 30, nameLength);
    if (utf8.decode(actualName, allowMalformed: true) != name) continue;
    members[name] = (start: start, size: compressed);
  }
  if (cursor != centralEnd) {
    throw const FormatException(
      'APK central directory has an unsupported trailer.',
    );
  }
  return members;
}

class _VerifiedBlockCache {
  _VerifiedBlockCache(this.root, this.target, this.limit);

  static final activeRoots = <String>{};
  static final _blockName = RegExp(r'^[0-9a-f]{64}\.block$');
  static final _pendingName = RegExp(r'^[0-9a-f]{64}\.pending$');
  final Directory root;
  final Directory target;
  final int limit;
  final _sizes = <String, int>{};
  final _olderBlocks = <({File file, DateTime modified})>[];
  int _usedBytes = 0;
  bool _budgetLoaded = false;
  Future<void> _writes = Future<void>.value();

  static Future<_VerifiedBlockCache?> open(
    Directory? storage,
    String apkSha256,
    int limit,
  ) async {
    if (storage == null ||
        await FileSystemEntity.type(storage.path, followLinks: false) !=
            FileSystemEntityType.directory) {
      return null;
    }
    try {
      final appStorage = await storage.resolveSymbolicLinks();
      final root = Directory(
        '$appStorage${Platform.pathSeparator}'
        'oculum-android-update-blocks-v1',
      );
      final target = Directory(
        '${root.path}${Platform.pathSeparator}$apkSha256',
      );
      if (await _ensureDirectory(root) && await _ensureDirectory(target)) {
        return _VerifiedBlockCache(root, target, limit);
      }
    } on FileSystemException {
      // The device can still install the update when storage is unavailable.
    }
    return null;
  }

  static Future<bool> _ensureDirectory(Directory directory) async {
    if (await FileSystemEntity.type(directory.path, followLinks: false) ==
        FileSystemEntityType.notFound) {
      await directory.create();
    }
    return await FileSystemEntity.type(directory.path, followLinks: false) ==
        FileSystemEntityType.directory;
  }

  Future<bool> _directoriesIntact() async =>
      await FileSystemEntity.type(root.path, followLinks: false) ==
          FileSystemEntityType.directory &&
      await FileSystemEntity.type(target.path, followLinks: false) ==
          FileSystemEntityType.directory;

  File _file(String hash, String suffix) =>
      File('${target.path}${Platform.pathSeparator}$hash.$suffix');

  Future<Uint8List?> read(_Segment segment) async {
    try {
      if (!await _directoriesIntact()) return null;
      final file = _file(segment.sha256, 'block');
      if (await FileSystemEntity.type(file.path, followLinks: false) !=
          FileSystemEntityType.file) {
        return null;
      }
      final open = await file.open();
      try {
        if (await open.length() != segment.bytes) return null;
        final bytes = await open.read(segment.bytes);
        return bytes.length == segment.bytes && _digest(bytes) == segment.sha256
            ? bytes
            : null;
      } finally {
        await open.close();
      }
    } on FileSystemException {
      return null;
    }
  }

  Future<void> _loadBudget() async {
    _sizes.clear();
    _olderBlocks.clear();
    _usedBytes = 0;
    await for (final directory in root.list(followLinks: false)) {
      if (directory is! Directory ||
          !_sha256.hasMatch(
            directory.uri.pathSegments.where((part) => part.isNotEmpty).last,
          )) {
        continue;
      }
      await for (final child in directory.list(followLinks: false)) {
        if (child is! File) continue;
        final name = child.uri.pathSegments.last;
        if (_blockName.hasMatch(name)) {
          final stat = await child.stat();
          if (stat.type != FileSystemEntityType.file) continue;
          _usedBytes += stat.size;
          _sizes[child.path] = stat.size;
          if (directory.path != target.path) {
            _olderBlocks.add((file: child, modified: stat.modified));
          }
        } else if (_pendingName.hasMatch(name)) {
          await child.delete();
        }
      }
    }
    _olderBlocks.sort((a, b) => b.modified.compareTo(a.modified));
    _budgetLoaded = true;
  }

  Future<void> save(_Segment segment, Uint8List verified) {
    // Parallel downloads share one budget and each write commits independently.
    _writes = _writes.then((_) async {
      try {
        if (!await _directoriesIntact() || verified.length > limit) return;
        if (!_budgetLoaded) await _loadBudget();
        final block = _file(segment.sha256, 'block');
        final type = await FileSystemEntity.type(
          block.path,
          followLinks: false,
        );
        if (type != FileSystemEntityType.file &&
            type != FileSystemEntityType.notFound) {
          return;
        }
        final replaceBytes = _sizes[block.path] ?? 0;
        while (_usedBytes - replaceBytes + verified.length > limit &&
            _olderBlocks.isNotEmpty) {
          final old = _olderBlocks.removeLast().file;
          if (await FileSystemEntity.type(
                    old.parent.path,
                    followLinks: false,
                  ) !=
                  FileSystemEntityType.directory ||
              await FileSystemEntity.type(old.path, followLinks: false) !=
                  FileSystemEntityType.file) {
            continue;
          }
          await old.delete();
          _usedBytes -= _sizes.remove(old.path) ?? 0;
        }
        // Keep this attempt's committed prefix rather than evicting it as more
        // of a large target arrives.
        if (_usedBytes - replaceBytes + verified.length > limit) return;
        final pending = _file(segment.sha256, 'pending');
        await pending.create(exclusive: true);
        try {
          await pending.writeAsBytes(verified, flush: true);
          if (!await _directoriesIntact()) return;
          final destination = await FileSystemEntity.type(
            block.path,
            followLinks: false,
          );
          if (destination != FileSystemEntityType.file &&
              destination != FileSystemEntityType.notFound) {
            return;
          }
          await pending.rename(block.path);
          _sizes[block.path] = verified.length;
          _usedBytes += verified.length - replaceBytes;
        } finally {
          if (await _directoriesIntact() &&
              await FileSystemEntity.type(pending.path, followLinks: false) ==
                  FileSystemEntityType.file) {
            await pending.delete();
          }
        }
      } on FileSystemException {
        // Storage errors cannot invalidate data already verified in memory.
      }
    });
    return _writes;
  }
}

class OculumAndroidIncrementalPlan {
  OculumAndroidIncrementalPlan._({
    required this.versionCode,
    required this.changedCount,
    required this.downloadBytes,
    required this.inlineBytes,
    required this.reusedBytes,
    required this.cachedBytes,
    required this.deduplicatedBytes,
    required this.isNoOp,
    required this.apkSha256,
    required int apkBytes,
    required Uri apkUrl,
    required File installedApk,
    required List<_Segment> segments,
    required List<_SegmentRead> reads,
    required _VerifiedBlockCache? cache,
  }) : _apkBytes = apkBytes,
       _apkUrl = apkUrl,
       _installedApk = installedApk,
       _segments = segments,
       _reads = reads,
       _cache = cache;

  final int versionCode;
  final int changedCount;
  final int downloadBytes;
  final int inlineBytes;
  final int reusedBytes;
  final int cachedBytes;
  final int deduplicatedBytes;
  final bool isNoOp;
  final String apkSha256;
  final int _apkBytes;
  final Uri _apkUrl;
  final File _installedApk;
  final List<_Segment> _segments;
  final List<_SegmentRead> _reads;
  final _VerifiedBlockCache? _cache;

  bool get canStage => !isNoOp && (reusedBytes > 0 || cachedBytes > 0);

  static Future<OculumAndroidIncrementalPlan> prepare({
    required Uint8List manifestBytes,
    required String manifestSha256,
    required String commit,
    required int runId,
    required Uri apkUrl,
    required int apkBytes,
    required String apkSha256,
    required File installedApk,
    required int installedVersionCode,
    Directory? blockCacheDirectory,
    int blockCacheLimitBytes = _maxBlockCacheBytes,
  }) async {
    if (blockCacheLimitBytes < 1 ||
        blockCacheLimitBytes > _maxBlockCacheBytes) {
      throw ArgumentError.value(blockCacheLimitBytes, 'blockCacheLimitBytes');
    }
    final manifest = _decodeManifest(
      manifestBytes,
      manifestSha256: manifestSha256,
      commit: commit,
      runId: runId,
      apkUrl: apkUrl,
      apkBytes: apkBytes,
      apkSha256: apkSha256,
    );
    if (await FileSystemEntity.type(installedApk.path, followLinks: false) !=
            FileSystemEntityType.file ||
        installedVersionCode < 1 ||
        installedVersionCode > manifest.versionCode) {
      throw StateError('Installed APK cannot be used for this Android update.');
    }
    final reads = <_SegmentRead>[];
    var downloadBytes = 0;
    var inlineBytes = 0;
    var reusedBytes = 0;
    var cachedBytes = 0;
    var deduplicatedBytes = 0;
    var changedCount = 0;
    _VerifiedBlockCache? cache;
    final isNoOp = installedVersionCode == manifest.versionCode;
    if (isNoOp) {
      if (await installedApk.length() != apkBytes ||
          await _fileDigest(installedApk) != apkSha256) {
        throw StateError(
          'This Android version code is already installed with different bytes.',
        );
      }
      reusedBytes = apkBytes;
    } else {
      cache = await _VerifiedBlockCache.open(
        blockCacheDirectory,
        apkSha256,
        blockCacheLimitBytes,
      );
      final local = <_BlockKey, int>{};
      final source = await installedApk.open();
      try {
        final members = await _zipMembers(source, {
          for (final segment in manifest.segments)
            if (segment.member != null) segment.member!,
        });
        for (final segment in manifest.segments) {
          if (segment.inline != null) continue;
          final key = _blockKey(segment);
          if (local.containsKey(key)) continue;
          final member = members[segment.member];
          final relative = segment.relativeOffset;
          if (member != null &&
              relative != null &&
              relative <= member.size - segment.bytes) {
            final start = member.start + relative;
            if (_digest(await _readExact(source, start, segment.bytes)) ==
                segment.sha256) {
              local[key] = start;
            }
          }
        }
      } finally {
        await source.close();
      }
      final firstOutput = <_BlockKey, int>{};
      for (final segment in manifest.segments) {
        final key = _blockKey(segment);
        final installedOffset = local[key];
        final previousOffset = firstOutput[key];
        if (segment.inline != null) {
          inlineBytes += segment.bytes;
          reads.add((source: _SegmentSource.inline, offset: 0));
        } else if (installedOffset != null) {
          reusedBytes += segment.bytes;
          reads.add((
            source: _SegmentSource.installed,
            offset: installedOffset,
          ));
        } else if (previousOffset != null) {
          deduplicatedBytes += segment.bytes;
          reads.add((source: _SegmentSource.previous, offset: previousOffset));
        } else if (cache != null && await cache.read(segment) != null) {
          cachedBytes += segment.bytes;
          reads.add((source: _SegmentSource.cached, offset: 0));
        } else {
          downloadBytes += segment.bytes;
          changedCount++;
          reads.add((source: _SegmentSource.network, offset: 0));
        }
        firstOutput.putIfAbsent(key, () => segment.offset);
      }
    }
    return OculumAndroidIncrementalPlan._(
      versionCode: manifest.versionCode,
      changedCount: changedCount,
      downloadBytes: downloadBytes,
      inlineBytes: inlineBytes,
      reusedBytes: reusedBytes,
      cachedBytes: cachedBytes,
      deduplicatedBytes: deduplicatedBytes,
      isNoOp: isNoOp,
      apkSha256: apkSha256,
      apkBytes: apkBytes,
      apkUrl: apkUrl,
      installedApk: installedApk,
      segments: manifest.segments,
      reads: List.unmodifiable(reads),
      cache: cache,
    );
  }

  Future<File> stage({
    required Directory workDirectory,
    required http.Client client,
    Future<void> Function()? beforeNetwork,
    void Function(int received, int total)? onProgress,
  }) async {
    if (!canStage) {
      throw StateError(
        'This Android plan does not need or cannot use incremental staging.',
      );
    }
    if (await FileSystemEntity.type(workDirectory.path, followLinks: false) !=
            FileSystemEntityType.directory ||
        await FileSystemEntity.type(_installedApk.path, followLinks: false) !=
            FileSystemEntityType.file) {
      throw StateError(
        'Android update requires ordinary files in its private cache.',
      );
    }
    final root = _cache?.root.path;
    if (root != null && !_VerifiedBlockCache.activeRoots.add(root)) {
      throw StateError('An Android update is already writing to this cache.');
    }
    try {
      final attempt = await workDirectory.createTemp('oculum-verified-apk-');
      final staged = File('${attempt.path}${Platform.pathSeparator}oculum.apk');
      try {
        await staged.create(exclusive: true);
        final source = await _installedApk.open();
        try {
          final output = await staged.open(mode: FileMode.write);
          try {
            await _reconstruct(
              source,
              output,
              client,
              beforeNetwork,
              onProgress,
            );
            await output.flush();
          } finally {
            await output.close();
          }
        } finally {
          await source.close();
        }
        if (await staged.length() != _apkBytes ||
            await _fileDigest(staged) != apkSha256) {
          throw const FormatException(
            'Reconstructed APK did not match the release SHA-256.',
          );
        }
        return staged;
      } catch (_) {
        try {
          if (await staged.exists()) await staged.delete();
          await attempt.delete();
        } on FileSystemException {
          // An incomplete candidate never reaches the Android installer.
        }
        rethrow;
      }
    } finally {
      if (root != null) _VerifiedBlockCache.activeRoots.remove(root);
    }
  }

  Future<void> _reconstruct(
    RandomAccessFile source,
    RandomAccessFile output,
    http.Client client,
    Future<void> Function()? beforeNetwork,
    void Function(int received, int total)? onProgress,
  ) async {
    final transport = _ApkRangeReader(
      client,
      _apkUrl,
      _apkBytes,
      beforeNetwork,
    );
    var downloaded = 0;
    onProgress?.call(0, downloadBytes);
    bool needsNetwork(int index) =>
        _reads[index].source == _SegmentSource.network;
    var next = 0;
    while (next < _segments.length) {
      final batch = <({int first, int end, int bytes, bool remote})>[];
      var downloads = 0;
      while (next < _segments.length && batch.length < 16) {
        final first = next;
        final remote = needsNetwork(first);
        if (remote && downloads == _maxParallel) break;
        var bytes = _segments[next++].bytes;
        if (remote) {
          downloads++;
          while (next < _segments.length &&
              needsNetwork(next) &&
              bytes + _segments[next].bytes <= _maxSegment) {
            bytes += _segments[next++].bytes;
          }
        }
        batch.add((first: first, end: next, bytes: bytes, remote: remote));
      }
      final fetched = <int, Uint8List>{};
      await Future.wait([
        for (final range in batch)
          if (range.remote)
            transport.fetch(_segments[range.first].offset, range.bytes).then((
              data,
            ) async {
              var cursor = 0;
              var hasMismatch = false;
              for (var index = range.first; index < range.end; index++) {
                final segment = _segments[index];
                final bytes = Uint8List.sublistView(
                  data,
                  cursor,
                  cursor + segment.bytes,
                );
                cursor += segment.bytes;
                if (_digest(bytes) == segment.sha256) {
                  await _cache?.save(segment, bytes);
                  downloaded += segment.bytes;
                  onProgress?.call(downloaded, downloadBytes);
                } else {
                  hasMismatch = true;
                }
              }
              if (hasMismatch) {
                throw const FormatException(
                  'Downloaded APK segment SHA-256 mismatch.',
                );
              }
              fetched[range.first] = data;
            }),
      ]);
      for (final range in batch) {
        if (range.remote) {
          await output.writeFrom(fetched.remove(range.first)!);
          continue;
        }
        final read = _reads[range.first];
        final segment = _segments[range.first];
        final data = switch (read.source) {
          _SegmentSource.inline => segment.inline!,
          _SegmentSource.installed => await _readExact(
            source,
            read.offset,
            range.bytes,
          ),
          _SegmentSource.cached => await _cache!.read(segment),
          _SegmentSource.previous => await _readExact(
            output,
            read.offset,
            range.bytes,
          ),
          _SegmentSource.network => throw StateError('Missing Android range.'),
        };
        if (data == null ||
            (read.source != _SegmentSource.cached &&
                read.source != _SegmentSource.inline &&
                _digest(data) != segment.sha256)) {
          throw const FormatException(
            'A local APK block changed after planning. Prepare a new plan.',
          );
        }
        if (read.source == _SegmentSource.previous) {
          await output.setPosition(segment.offset);
        }
        await output.writeFrom(data);
      }
    }
  }
}

class _ApkRangeReader {
  _ApkRangeReader(this.client, this.origin, this.total, this.beforeNetwork);

  final http.Client client;
  final Uri origin;
  final int total;
  final Future<void> Function()? beforeNetwork;
  Uri? _cdn;

  bool _trusted(Uri uri) =>
      uri.scheme == 'https' &&
      uri.port == 443 &&
      uri.userInfo.isEmpty &&
      !uri.hasFragment &&
      (uri == origin ||
          const {
            'release-assets.githubusercontent.com',
            'objects.githubusercontent.com',
          }.contains(uri.host));

  Future<Uint8List> fetch(int offset, int bytes) async {
    var url = _cdn ?? origin;
    final end = offset + bytes - 1;
    var refreshed = false;
    for (var attempt = 0; attempt < 5; attempt++) {
      if (!_trusted(url)) {
        throw const FormatException('Untrusted Android APK redirect.');
      }
      final request = http.Request('GET', url)..followRedirects = false;
      request.headers['Range'] = 'bytes=$offset-$end';
      request.headers['Accept-Encoding'] = 'identity';
      await beforeNetwork?.call();
      final response = await client
          .send(request)
          .timeout(const Duration(seconds: 30));
      if (!refreshed &&
          url != origin &&
          const {401, 403, 404, 410}.contains(response.statusCode)) {
        // A paused transfer may outlive the signed CDN redirect.
        await response.stream.listen(null).cancel();
        if (_cdn == url) _cdn = null;
        url = origin;
        refreshed = true;
        continue;
      }
      if (const {301, 302, 303, 307, 308}.contains(response.statusCode)) {
        final location = response.headers['location'];
        await response.stream.listen(null).cancel();
        if (location == null || location.isEmpty) {
          throw const FormatException(
            'Missing Android APK redirect destination.',
          );
        }
        url = url.resolve(location);
        continue;
      }
      final encoding = response.headers['content-encoding'];
      if (response.statusCode != 206 ||
          response.contentLength != bytes ||
          response.headers['content-range'] != 'bytes $offset-$end/$total' ||
          (encoding != null && encoding.toLowerCase() != 'identity')) {
        await response.stream.listen(null).cancel();
        throw const FormatException(
          'Server did not return the exact Android APK range.',
        );
      }
      final result = Uint8List(bytes);
      var received = 0;
      final input = StreamIterator(response.stream);
      final clock = Stopwatch()..start();
      try {
        const limit = Duration(seconds: 45);
        while (await input.moveNext().timeout(limit - clock.elapsed)) {
          final chunk = input.current;
          if (chunk.length > bytes - received) {
            throw const FormatException(
              'Android APK range exceeded its declared length.',
            );
          }
          result.setRange(received, received + chunk.length, chunk);
          received += chunk.length;
        }
      } finally {
        await input.cancel();
      }
      if (received != bytes) {
        throw const FormatException('Incomplete Android APK range.');
      }
      if (url != origin) _cdn = url;
      return result;
    }
    throw const FormatException('Android APK redirect limit reached.');
  }
}
