import 'dart:io';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_audio.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('la stessa traccia resta in corso e la prossima entra in crossfade',
      () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const global = 'xyz.luan/audioplayers.global';
    const playerChannel = 'xyz.luan/audioplayers';
    const codec = StandardMethodCodec();
    const tracks = [
      'oculum/lite/audio/sotterraneo.wav',
      'oculum/lite/audio/quiete-dungeon.wav',
      'oculum/lite/audio/scontro-dungeon.wav',
    ];
    final cache = AudioCache.instance.loadedFiles;
    final original = {for (final name in tracks) name: cache[name]};
    for (final name in tracks) {
      cache[name] = File('assets/' + name).absolute.uri;
    }

    final channels = <MethodChannel>[];
    final volumes = <Object?, double>{};
    var overlap = false;
    var starts = 0;
    void mock(String name, Future<Object?> Function(MethodCall) handler) {
      final channel = MethodChannel(name);
      messenger.setMockMethodCallHandler(channel, handler);
      channels.add(channel);
    }

    mock(global, (_) async => null);
    mock(global + '/events', (_) async => null);
    mock(playerChannel, (call) async {
      final args = call.arguments as Map;
      final id = args['playerId'];
      final events = playerChannel + '/events/' + id.toString();
      if (call.method == 'create') mock(events, (_) async => null);
      if (call.method == 'setSourceUrl') {
        await messenger.handlePlatformMessage(
          events,
          codec.encodeSuccessEnvelope({'event': 'audio.onPrepared', 'value': true}),
          (_) {},
        );
      }
      if (call.method == 'resume') starts++;
      if (call.method == 'setVolume') {
        volumes[id] = (args['volume'] as num).toDouble();
        if (volumes.values.where((value) => value > .02).length >= 2) {
          overlap = true;
        }
      }
      if (call.method == 'dispose') volumes.remove(id);
      return null;
    });

    final audio = OculumLiteAudio();
    addTearDown(() async {
      audio.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 35));
      for (final channel in channels) {
        messenger.setMockMethodCallHandler(channel, null);
      }
      for (final entry in original.entries) {
        final value = entry.value;
        if (value == null) {
          cache.remove(entry.key);
        } else {
          cache[entry.key] = value;
        }
      }
    });
    final run = LiteRun(seed: 251, biome: LiteBiome.dungeon,
        hero: LiteHero.evasore, weapon: LiteWeapon.arco)
      ..enemies.clear()
      ..position = const Point(8, 12);
    final enemy = LiteEnemy(34000, LiteEnemyKind.slime, const Point(10, 12), 100)
      ..guard = LiteGuard(const Point(10, 12));
    run.enemies.add(enemy);

    Future<void> waitFor(bool Function() event) async {
      for (var tick = 0; tick < 30 && !event(); tick++) {
        await Future<void>.delayed(const Duration(milliseconds: 30));
      }
      expect(event(), isTrue);
    }

    audio.update(run, playing: true);
    await waitFor(() => starts == 1);
    enemy.guard!.mode = LiteGuardMode.indaga;
    audio.update(run, playing: true);
    expect(starts, 1);
    enemy.guard!.mode = LiteGuardMode.allerta;
    audio.update(run, playing: true);
    await waitFor(() => starts == 2 && overlap);
    enemy.guard!.mode = LiteGuardMode.ronda;
    run.time += .2;
    audio.update(run, playing: true);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(starts, 2);
    run.time += .8;
    audio.update(run, playing: true);
    await waitFor(() => starts == 3);
    audio.update(run, playing: false, shopping: true);
    await waitFor(() => starts == 4);
    audio.update(run, playing: false, shopping: true);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(starts, 4);
    audio.update(run, playing: true);
    await waitFor(() => starts == 5);
  });
}
