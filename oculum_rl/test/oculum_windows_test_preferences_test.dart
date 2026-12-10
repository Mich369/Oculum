import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/services/oculum_save_profile.dart';
import 'package:oculum_rl/services/oculum_windows_test_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

OculumWindowsTestPreferences _storeAt(Directory directory) =>
    OculumWindowsTestPreferences(() async => directory);

void main() {
  late Directory directory;
  late File legacy;
  late File isolated;
  late OculumWindowsTestPreferences store;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('oculum-rl-preferences-');
    legacy = File.fromUri(directory.uri.resolve('shared_preferences.json'));
    isolated = File.fromUri(
      directory.uri.resolve('shared_preferences_test.json'),
    );
    store = _storeAt(directory);
  });

  tearDown(() async {
    for (final entity in await directory.list().toList()) {
      await entity.delete();
    }
    await directory.delete();
  });

  const music = 'flutter.oculum_lite_audio_musica__test';
  const session = 'flutter.oculum-rl-online-session__test';

  test('configures the adapter only for the Windows Test profile', () {
    final previous = SharedPreferencesStorePlatform.instance;
    addTearDown(() => SharedPreferencesStorePlatform.instance = previous);
    configureOculumWindowsTestPreferences();
    if (Platform.isWindows && oculumSaveProfile == 'test') {
      expect(
        SharedPreferencesStorePlatform.instance,
        isA<OculumWindowsTestPreferences>(),
      );
    } else {
      expect(SharedPreferencesStorePlatform.instance, same(previous));
    }
  });

  test('copies only Test keys and preserves the rollback snapshot', () async {
    final source = jsonEncode({
      music: 0.3,
      'flutter.oculum_lite_v1_1__test.backup': 'backup Test',
      'flutter.oculum_lite_audio_musica': 0.8,
      'flutter.oculum-rl-online-session': 'identità normale fittizia',
      session: 'identità Test fittizia',
      'flutter.sb-sample-pkce-code-verifier': 'verificatore fittizio',
      'flutter.unrelated__test': 'altro prodotto',
    });
    await legacy.writeAsString(source);

    expect(await store.getAll(), {
      music: 0.3,
      'flutter.oculum_lite_v1_1__test.backup': 'backup Test',
      session: 'identità Test fittizia',
    });
    expect(await store.setValue('Double', music, 0.5), isTrue);
    expect(await store.remove(session), isTrue);
    expect(await legacy.readAsString(), source);

    final restarted = _storeAt(directory);
    expect(await restarted.getAll(), {
      music: 0.5,
      'flutter.oculum_lite_v1_1__test.backup': 'backup Test',
    });
  });

  test(
    'combines concurrent changes to the isolated file',
    () async {
      final first = store;
      final migrationSource = legacy;
      final second = _storeAt(directory);
      expect(await first.getAll(), isEmpty);
      expect(await second.getAll(), isEmpty);

      const mute = 'flutter.oculum_lite_audio_muto__test';
      expect(
        await Future.wait([
          first.setValue('Double', music, 0.7),
          second.setValue('Bool', mute, true),
        ]),
        [true, true],
      );

      expect(await first.getAll(), {music: 0.7, mute: true});
      expect(
        await first.clearWithParameters(
          ClearParameters(
            filter: PreferencesFilter(prefix: 'flutter.', allowList: {mute}),
          ),
        ),
        isTrue,
      );
      expect(await second.getAll(), {music: 0.7});
      expect(await migrationSource.exists(), isFalse);
    },
    // The test waits for Windows file locks and flushes to disk.
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'waits for the Windows lock before accessing the isolated file',
    () async {
      final lockFile = File.fromUri(
        directory.uri.resolve('shared_preferences_test.lock'),
      );
      final otherHandle = await lockFile.open(mode: FileMode.append);
      await otherHandle.lock(FileLock.exclusive);
      final pending = expectLater(store.getAll(), completion(isEmpty));
      late final bool existedDuringLock;
      try {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        existedDuringLock = await isolated.exists();
      } finally {
        await otherHandle.close();
      }
      await pending;
      expect(existedDuringLock, isFalse);
      expect(await isolated.exists(), isTrue);
    },
    skip: !Platform.isWindows,
  );

  test(
    'retries a failed first migration and preserves a damaged target',
    () async {
      await legacy.writeAsString('{');
      await expectLater(store.getAll(), throwsFormatException);
      expect(await isolated.exists(), isFalse);

      await legacy.writeAsString(jsonEncode({music: 0.8}));
      expect(await store.getAll(), {music: 0.8});

      await isolated.writeAsString('{');
      await expectLater(store.getAll(), throwsFormatException);
      expect(await isolated.readAsString(), '{');
      expect(await legacy.readAsString(), jsonEncode({music: 0.8}));
    },
  );
}
