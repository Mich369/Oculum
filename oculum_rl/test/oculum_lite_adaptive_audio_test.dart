import 'dart:io';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_audio.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _enemyAt = Point<double>(24, 7);
const _heroAt = Point<double>(20, 7);

LiteRun _run(LiteBiome biome, {int players = 1}) =>
    LiteRun(
        seed: 41119,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.spadaScudo,
        playerCount: players,
        explorationRoutes: true,
        biome: biome,
      )
      ..enemies.clear()
      ..fauna.clear()
      ..obstacles.clear()
      ..position = _heroAt;

LiteEnemy _patrol(LiteEnemyKind kind) => LiteEnemy(6100, kind, _enemyAt, 120)
  ..guard = (LiteGuard(_enemyAt)..facing = const Point(-1, 0))
  ..cooldown = 80;

void _tick(LiteRun run, double seconds) {
  while (seconds > 1e-8) {
    final elapsed = min(.1, seconds);
    run.step(elapsed);
    seconds -= elapsed;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('an interrupted dungeon combat track starts on a retry', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const global = 'xyz.luan/audioplayers.global';
    const player = 'xyz.luan/audioplayers';
    const track = 'oculum/lite/audio/scontro-dungeon.wav';
    const codec = StandardMethodCodec();
    final channels = <MethodChannel>[];
    void mock(String name, Future<Object?> Function(MethodCall) handler) {
      final channel = MethodChannel(name);
      messenger.setMockMethodCallHandler(channel, handler);
      channels.add(channel);
    }

    final cached = AudioCache.instance.loadedFiles;
    final original = cached[track];
    cached[track] = File('assets/$track').absolute.uri;
    var resumes = 0;
    var playing = false;
    mock(global, (_) async => null);
    mock('$global/events', (_) async => null);
    mock(player, (call) async {
      final arguments = call.arguments as Map;
      final events = '$player/events/${arguments['playerId']}';
      if (call.method == 'create') mock(events, (_) async => null);
      if (call.method == 'setSourceUrl') {
        await messenger.handlePlatformMessage(
          events,
          codec.encodeSuccessEnvelope({
            'event': 'audio.onPrepared',
            'value': true,
          }),
          (_) {},
        );
      }
      if (call.method == 'resume') {
        resumes++;
        if (resumes == 1)
          throw PlatformException(code: 'temporary-output-busy');
        playing = true;
      }
      return null;
    });
    final audio = OculumLiteAudio();
    addTearDown(() async {
      audio.dispose();
      await Future<void>.delayed(Duration.zero);
      for (final channel in channels) {
        messenger.setMockMethodCallHandler(channel, null);
      }
      if (original == null) {
        cached.remove(track);
      } else {
        cached[track] = original;
      }
    });

    final run = _run(LiteBiome.dungeon)
      ..enemies.add(
        LiteEnemy(12, LiteEnemyKind.slime, _enemyAt, 120)
          ..attackTarget = _heroAt,
      );
    expect(LiteAdaptiveSoundtrack().cue(run).track, 'scontro-dungeon');
    audio.update(run, playing: true);
    for (var tick = 0; tick < 20 && !playing; tick++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      audio.update(run, playing: true);
    }
    expect(resumes, 2);
    expect(playing, isTrue);
  });

  test('co-op applies attenuation after personal volume and mute', () {
    final solo = OculumLiteAudio()
      ..musicVolume = .8
      ..effectsVolume = .7;
    final coop = OculumLiteAudio(cooperative: true)
      ..musicVolume = .8
      ..effectsVolume = .7;
    addTearDown(solo.dispose);
    addTearDown(coop.dispose);
    expect(coop.musicOutput, closeTo(solo.musicOutput * .75, 1e-9));
    expect(coop.effectsOutput, closeTo(solo.effectsOutput * .60, 1e-9));
    coop.muted = true;
    expect(coop.musicOutput, 0);
    expect(coop.effectsOutput, 0);
    expect(coop.musicVolume, .8);
    expect(coop.effectsVolume, .7);
  });

  test('each area changes from exploration to combat and back', () {
    for (final area in LiteBiome.values) {
      final director = LiteAdaptiveSoundtrack();
      final patrol = _patrol(LiteEnemyKind.scostubandito);
      final run = _run(area)..enemies.add(patrol);
      expect(director.cue(run).track, 'quiete-${area.name}');
      patrol.guard!.mode = LiteGuardMode.indaga;
      expect(director.cue(run).track, 'quiete-${area.name}');

      run.step(.02);
      expect(director.cue(run).track, 'scontro-${area.name}');
      final replica = LiteRun.fromJson(run.toJson(includeEffects: true));
      expect(director.cue(replica).track, 'scontro-${area.name}');

      run.position = const Point(3, 21);
      _tick(run, 3.2);
      expect(director.cue(run).track, 'quiete-${area.name}');
    }
  });

  test(
    'the standard Gran Scostumato keeps the theme without the giant’s intro',
    () {
      final director = LiteAdaptiveSoundtrack();
      final boss = _patrol(LiteEnemyKind.granScostumato);
      final run = _run(LiteBiome.deserto, players: 2)..enemies.add(boss);
      boss.guard!
        ..mode = LiteGuardMode.allerta
        ..attention = 12;
      run.obstacles.add(LiteObstacle(21.8, 6, .5, 2, fixedMap: true));
      run.step(.1);
      expect(director.cue(run), (track: 'quiete-deserto', banditIntro: false));

      run.obstacles.clear();
      run.step(.02);
      final firstFrame = LiteRun.fromJson(run.toJson(includeEffects: true));
      expect(director.cue(firstFrame), (
        track: 'boss-banda',
        banditIntro: false,
      ));
      expect(
        firstFrame.combatImpacts.any(
          (impact) =>
              impact.target == LiteImpactTarget.banditSpotted &&
              impact.enemyKind == LiteEnemyKind.granScostumato,
        ),
        isTrue,
      );
      expect(director.cue(LiteRun.fromJson(run.toJson(includeEffects: true))), (
        track: 'boss-banda',
        banditIntro: false,
      ));

      run.position = const Point(3, 21);
      _tick(run, 3.2);
      expect(director.cue(run).track, 'quiete-deserto');

      boss
        ..position = _enemyAt
        ..guard!.facing = const Point(-1, 0);
      run.position = _heroAt;
      run.step(.02);
      expect(director.cue(run), (track: 'boss-banda', banditIntro: false));
      director.reset();
      expect(director.cue(run), (track: 'boss-banda', banditIntro: false));
    },
  );

  test('dedicated boss themes win over combat and ordinary elites', () {
    final director = LiteAdaptiveSoundtrack();
    final run = _run(LiteBiome.orea)
      ..enemies.addAll([
        LiteEnemy(6101, LiteEnemyKind.forestDemon, _enemyAt, 120)
          ..attackTarget = _heroAt,
        LiteEnemy(6102, LiteEnemyKind.ombra, _enemyAt, 120)
          ..attackTarget = _heroAt,
        LiteEnemy(6103, LiteEnemyKind.veyrth, _enemyAt, 120),
      ]);
    expect(director.cue(run).track, 'ombra');
    run.enemies.last.attackTarget = _heroAt;
    expect(director.cue(run).track, 'veyrth');
    run.enemies[1].hp = run.enemies[2].hp = 0;
    expect(director.cue(run).track, 'elite');
    run.enemies[0].hp = 0;
    expect(director.cue(run).track, 'elite');
    expect(director.phase, LiteMusicPhase.conclusione);
    run.time += .91;
    expect(director.cue(run).track, 'quiete-orea');
    expect(director.phase, LiteMusicPhase.esplorazione);
  });
}
