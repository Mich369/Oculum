import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

import 'oculum_lite_save_files_native.dart';
import 'oculum_save_profile.dart';

void configureOculumWindowsTestPreferences() {
  if (Platform.isWindows && oculumSaveProfile == 'test') {
    SharedPreferencesStorePlatform.instance = OculumWindowsTestPreferences(
      getApplicationSupportDirectory,
    );
  }
}

/// Keeps the Test edition's legacy SharedPreferences API on its own file.
/// The application support directory and the native save directory stay put.
class OculumWindowsTestPreferences extends SharedPreferencesStorePlatform {
  OculumWindowsTestPreferences(this._directory);

  final Future<Directory> Function() _directory;
  static const _prefix = 'flutter.';
  static const _legacy = 'shared_preferences';
  static const _test = 'shared_preferences_test';
  static final _legacyTestKey = RegExp(
    r'^flutter\.(?:oculum_lite_|oculum_rl_)[a-zA-Z0-9_]+__test(?:\.backup)?$',
  );
  static Future<void> _pending = Future<void>.value();

  bool _matches(String key, PreferencesFilter filter) =>
      key.startsWith(filter.prefix) &&
      (filter.allowList?.contains(key) ?? true);

  @override
  Future<Map<String, Object>> getAll() => getAllWithPrefix(_prefix);

  @override
  Future<Map<String, Object>> getAllWithPrefix(String prefix) =>
      getAllWithParameters(
        GetAllParameters(filter: PreferencesFilter(prefix: prefix)),
      );

  @override
  Future<Map<String, Object>> getAllWithParameters(
    GetAllParameters parameters,
  ) => _withPreferences(
    (_, values) async => {
      for (final entry in values.entries)
        if (_matches(entry.key, parameters.filter)) entry.key: entry.value,
    },
  );

  @override
  Future<bool> clear() => clearWithPrefix(_prefix);

  @override
  Future<bool> clearWithPrefix(String prefix) => clearWithParameters(
    ClearParameters(filter: PreferencesFilter(prefix: prefix)),
  );

  @override
  Future<bool> clearWithParameters(ClearParameters parameters) => _write(
    (values) =>
        values.removeWhere((key, _) => _matches(key, parameters.filter)),
  );

  @override
  Future<bool> remove(String key) => _write((values) => values.remove(key));

  @override
  Future<bool> setValue(String valueType, String key, Object value) =>
      _write((values) => values[key] = value);

  Future<bool> _write(void Function(Map<String, Object>) change) async {
    try {
      return await _withPreferences((files, values) async {
        change(values);
        await files.replace(_test, jsonEncode(values));
        return true;
      });
    } on FileSystemException {
      return false;
    }
  }

  Future<T> _withPreferences<T>(
    Future<T> Function(OculumLiteNativeSaveFiles, Map<String, Object>)
    operation,
  ) {
    final task = _pending.then((_) async {
      final directory = await _directory();
      await directory.create(recursive: true);
      final lockFile = File.fromUri(directory.uri.resolve('$_test.lock'));
      final lock = await lockFile.open(mode: FileMode.append);
      try {
        // Separate Test processes must read the latest disk state before editing.
        await lock.lock(FileLock.blockingExclusive);
        final files = OculumLiteNativeSaveFiles(directory);
        final values = await _read(files, _test) ?? await _migrate(files);
        return await operation(files, values);
      } finally {
        await lock.close();
      }
    });
    _pending = task.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return task;
  }

  Future<Map<String, Object>> _migrate(OculumLiteNativeSaveFiles files) async {
    final legacy = await _read(files, _legacy);
    final values = <String, Object>{
      for (final entry in (legacy ?? const <String, Object>{}).entries)
        if (_legacyTestKey.hasMatch(entry.key) ||
            entry.key == 'flutter.oculum-rl-online-session__test')
          entry.key: entry.value,
    };
    // Publishing the new file completes migration, even for an empty profile.
    // Leaving the old file untouched preserves the previous build's snapshot.
    await files.replace(_test, jsonEncode(values));
    return values;
  }

  Future<Map<String, Object>?> _read(
    OculumLiteNativeSaveFiles files,
    String name,
  ) async {
    final contents = await files.read(name);
    if (contents == null) return null;
    if (contents is FileSystemException) throw contents;
    try {
      final decoded = contents is String ? jsonDecode(contents) : null;
      if (decoded case final Map<String, Object?> values) {
        return {
          for (final entry in values.entries)
            if (entry.value case final Object value) entry.key: value,
        };
      }
    } on FormatException {
      // Avoid exposing a stored session in an exception message.
    }
    throw const FormatException('Archivio preferenze Windows illeggibile');
  }
}
