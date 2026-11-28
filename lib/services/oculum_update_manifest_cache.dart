import 'dart:io';
import 'dart:typed_data';

import 'package:pointycastle/digests/sha256.dart';

final _hashPattern = RegExp(r'^[0-9a-f]{64}$');
final _slotPattern = RegExp(r'^[a-z-]{1,36}$');

bool _matches(Uint8List bytes, int size, String checksum) =>
    bytes.length == size &&
    SHA256Digest()
            .process(bytes)
            .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
            .join() ==
        checksum;

/// Keeps one verified index per release channel and role (source or target).
Future<Uint8List> oculumReadOrFetchUpdateManifest({
  required Directory privateRoot,
  required String slot,
  required int bytes,
  required String sha256,
  required Future<Uint8List> Function() fetch,
}) async {
  if (!_slotPattern.hasMatch(slot) ||
      !_hashPattern.hasMatch(sha256) ||
      bytes < 1 ||
      bytes > 12 * 1024 * 1024) {
    throw ArgumentError('Invalid update manifest identity.');
  }
  final folder = Directory('${privateRoot.path}/oculum-update-manifests');
  final file = File('${folder.path}/$slot.json');
  var canCache = false;
  try {
    var kind = await FileSystemEntity.type(folder.path, followLinks: false);
    if (kind == FileSystemEntityType.notFound) {
      await folder.create();
      kind = await FileSystemEntity.type(folder.path, followLinks: false);
    }
    if (kind == FileSystemEntityType.directory) {
      final type = await FileSystemEntity.type(file.path, followLinks: false);
      canCache =
          type == FileSystemEntityType.notFound ||
          type == FileSystemEntityType.file;
      if (type == FileSystemEntityType.file && await file.length() == bytes) {
        final cached = await file.readAsBytes();
        if (_matches(cached, bytes, sha256)) return cached;
      }
    }
  } on FileSystemException {
    // Cache availability must not affect the published manifest.
  }
  final downloaded = await fetch();
  if (!_matches(downloaded, bytes, sha256)) {
    throw const FormatException('Update manifest does not match the release.');
  }
  if (canCache) {
    Directory? temporaryFolder;
    File? temporaryFile;
    try {
      temporaryFolder = await folder.createTemp('index-');
      temporaryFile = File('${temporaryFolder.path}/manifest.json');
      await temporaryFile.writeAsBytes(downloaded, flush: true);
      await temporaryFile.rename(file.path);
    } on FileSystemException {
      // The caller can still use its verified content.
    } finally {
      try {
        if (await temporaryFile?.exists() == true) {
          await temporaryFile!.delete();
        }
        await temporaryFolder?.delete();
      } on FileSystemException {
        // The temporary path is private to this attempt.
      }
    }
  }
  return downloaded;
}
