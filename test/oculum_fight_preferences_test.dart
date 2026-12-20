import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/motion.dart';
import 'package:oculum/fight/settings.dart';
import 'package:oculum/fight/sound.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Recorder extends Fake implements AudioPlayer {
  final paths = <String>[];
  int resumes = 0, closed = 0;
  double gain = 0;
  ReleaseMode? recordedMode;
  Completer<void>? loading;
  @override
  PlayerState state = PlayerState.stopped;
  @override
  Future<void> setSource(Source source) async {
    if (source is UrlSource) {
      expect(source.url, startsWith('assets/assets/fight/'));
      paths.add(source.url.substring('assets/assets/'.length));
    } else {
      paths.add((source as AssetSource).path);
    }
    await loading?.future;
  }

  @override
  Future<void> setVolume(double volume) async => gain = volume;
  @override
  Future<void> setReleaseMode(ReleaseMode releaseMode) async =>
      recordedMode = releaseMode;
  @override
  Future<void> pause() async => state = PlayerState.paused;
  @override
  Future<void> resume() async {
    resumes++;
    state = PlayerState.playing;
  }

  @override
  Future<void> stop() async => state = PlayerState.stopped;
  @override
  Future<void> dispose() async => closed++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Parte leggero e conserva il profilo manuale dopo due prove', () async {
    final s = FightSettings();
    await s.load();
    expect(s.detail, Detail.light);
    expect(s.needsProbe, isTrue);
    s.probeResult(Detail.balanced, '23 ms');
    expect(s.needsProbe, isFalse);
    expect(s.detail, Detail.balanced);
    s.select(Detail.light);
    s.probeResult(Detail.full, '14 ms');
    expect(s.detail, Detail.light);
    s.apply(() {
      s.flame = false;
      s.motion = false;
      s.speed = 2;
      s.field = 'colour';
      s.tint = const Color(0xff204433);
      s.volume = .4;
      s.fx = .1;
      s.music = 0;
      s.track = 'ombra';
    });
    await Future<void>.delayed(Duration.zero);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {FightSettings.key});
    final restored = FightSettings();
    await restored.load();
    expect(restored.detail, Detail.light);
    expect(restored.manual, isTrue);
    expect(restored.benchmark, '14 ms');
    expect(restored.flame, isFalse);
    expect(restored.motion, isFalse);
    expect(restored.speed, 2);
    expect(restored.field, 'colour');
    expect(restored.tint, s.tint);
    expect(restored.track, 'ombra');
    expect([restored.volume, restored.fx, restored.music], [.4, .1, 0]);
    restored.select(null);
    expect(restored.detail, Detail.full);
  });

  test(
    'Una modifica prima della lettura lascia intatte le altre opzioni',
    () async {
      SharedPreferences.setMockInitialValues({
        FightSettings.key: jsonEncode({
          'track': 'rame',
          'profile': 'full',
          'manual': true,
        }),
      });
      final s = FightSettings();
      s.apply(() => s.fx = 0);
      await s.load();
      expect(s.fx, 0);
      expect(s.track, 'rame');
      expect(s.detail, Detail.full);
      expect(s.manual, isTrue);
    },
  );

  test(
    'Dati incompleti non caricano tracce arbitrarie o valori fuori scala',
    () async {
      SharedPreferences.setMockInitialValues({
        FightSettings.key: jsonEncode({
          'track': '../test',
          'volume': 45,
          'music': -1,
          'fx': 'altissimo',
          'speed': 0,
          'profile': 'test',
          'field': false,
        }),
      });
      final s = FightSettings();
      await s.load();
      expect([s.volume, s.music, s.fx], [1, 0, .9]);
      expect(s.speed, 1);
      expect(s.track, 'eiva');
      expect(s.detail, Detail.light);
      expect(s.field, 'master');
    },
  );

  testWidgets(
    'Pannello accessibile a schermo stretto, scelta manuale e nuova prova',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 570));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var requested = 0;
      rerunFightProbe = () => requested++;
      addTearDown(() => rerunFightProbe = null);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showFightSettings(context, scope: 'playerA'),
                child: const Text('Mostra'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mostra'));
      await tester.pumpAndSettle();
      expect(find.text('Grafica e suoni'), findsOneWidget);
      await tester.ensureVisible(find.text('Bilanciato'));
      await tester.tap(find.text('Bilanciato'));
      await tester.pumpAndSettle();
      expect(fightSettings.manual, isTrue);
      expect(fightSettings.detail, Detail.balanced);
      await tester.ensureVisible(find.text('Colore'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Colore'));
      await tester.pumpAndSettle();
      expect(fightSettings.look('playerA').source, 'colour');
      expect(fightSettings.field, 'master');
      await tester.ensureVisible(find.byTooltip('Ametista'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Ametista'));
      await tester.pumpAndSettle();
      expect(
        fightSettings.look('playerA').base?.first,
        const Color(0xff402d58),
      );
      expect(fightSettings.look('playerB').empty, isTrue);
      expect(fightSettings.tint, const Color(0xff13444b));
      await tester.ensureVisible(find.text('Assedio'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Assedio'));
      await tester.pumpAndSettle();
      expect(fightSettings.track, 'assedio');
      await tester.ensureVisible(find.text('Rifai il test'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rifai il test'));
      await tester.pumpAndSettle();
      expect(requested, 1);
      expect(find.text('Grafica e suoni'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Massimo quattro effetti e una musica, nessun riavvio al cambio volume',
    (tester) async {
      final s = FightSettings();
      final channels = <_Recorder>[];
      final bus = FightSound(
        settings: s,
        createPlayer: () {
          final player = _Recorder();
          channels.add(player);
          return player;
        },
      );
      bus.play('blade');
      expect(channels, isEmpty);
      bus.enable();
      bus.enable();
      bus.play('../test');
      await tester.pump();
      expect(channels, hasLength(1));
      expect(channels.first.recordedMode, ReleaseMode.loop);
      expect(channels.first.paths, ['fight/eiva.mp3']);
      expect(channels.first.gain, s.volume * s.music);
      for (var i = 0; i < 8; i++) {
        bus.play('shield');
        await tester.pump();
      }
      expect(channels, hasLength(5));
      for (final fx in channels.skip(1)) {
        expect(fx.resumes, 2);
        expect(fx.recordedMode, ReleaseMode.release);
        expect(fx.gain, s.volume * s.fx);
        fx.state = PlayerState.completed;
      }
      s.apply(() => s.fx = .6);
      await tester.pump();
      expect(channels.last.resumes, 2);
      expect(channels.first.resumes, 1);
      s.apply(() => s.track = 'rame');
      await tester.pump();
      expect(channels.first.paths.last, 'fight/rame.mp3');
      bus.didChangeAppLifecycleState(AppLifecycleState.paused);
      await tester.pump();
      expect(channels.first.state, PlayerState.paused);
      expect(channels.last.state, PlayerState.stopped);
      bus.play('beam');
      bus.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await tester.pump();
      expect(channels.first.state, PlayerState.playing);
      expect(channels.first.paths.length, 2);
      expect(channels.last.state, PlayerState.stopped);
      s.apply(() => s.volume = 0);
      await tester.pump();
      bus.play('beam');
      await tester.pump();
      expect(channels.first.state, PlayerState.paused);
      expect(channels[1].paths.length, 2);
      bus.dispose();
      bus.dispose();
      await tester.pump();
      expect(channels.every((p) => p.closed == 1), isTrue);
      s.apply(() => s.volume = 1);
      await tester.pump();
      expect(channels.first.state, PlayerState.paused);
    },
  );

  testWidgets(
    'Salta una sola azione anche durante la decodifica, senza interrompere musica o reazioni',
    (tester) async {
      final pending = Completer<void>();
      final music = _Recorder();
      final beam = _Recorder()..loading = pending;
      final element = _Recorder();
      final reaction = _Recorder();
      final untagged = _Recorder();
      final slots = [music, beam, element, reaction, untagged].iterator;
      final bus = FightSound(
        settings: FightSettings(),
        createPlayer: () {
          slots.moveNext();
          return slots.current;
        },
      );
      bus.enable();
      bus.play('beam', eventId: 'attack');
      bus.play('el_fuoco', eventId: 'attack');
      bus.play('shield', eventId: 'response');
      bus.play('turn');
      await tester.pump();
      expect(beam.paths, ['fight/beam.mp3']);
      expect(element.state, PlayerState.playing);
      bus.stopEffects(eventId: 'attack');
      await tester.pump();
      expect(element.state, PlayerState.stopped);
      pending.complete();
      await tester.pump();
      expect(beam.resumes, 0);
      for (final voice in [music, reaction, untagged]) {
        expect(voice.state, PlayerState.playing);
        expect(voice.resumes, 1);
      }
      bus.stopEffects();
      await tester.pump();
      expect(reaction.state, PlayerState.stopped);
      expect(untagged.state, PlayerState.stopped);
      expect(music.state, PlayerState.playing);
      expect(music.resumes, 1);
      bus.dispose();
      await tester.pump();
    },
  );

  testWidgets(
    'Stop totale invalida anche effetti in caricamento, i nuovi cue restano disponibili',
    (tester) async {
      final pending = Completer<void>();
      final channels = <_Recorder>[];
      final bus = FightSound(
        settings: FightSettings(),
        createPlayer: () {
          final voice = _Recorder();
          if (channels.isNotEmpty) voice.loading = pending;
          channels.add(voice);
          return voice;
        },
      );
      bus.enable();
      bus.play('beam', eventId: 'cast');
      bus.play('el_acqua');
      await tester.pump();
      expect(channels, hasLength(3));
      expect(channels.last.paths, ['fight/el_acqua.mp3']);
      bus.stopEffects();
      bus.stopEffects();
      pending.complete();
      await tester.pump();
      expect(channels.skip(1).every((p) => p.resumes == 0), isTrue);
      for (var i = 0; i < 4; i++) {
        bus.play('hit', eventId: 'new');
      }
      await tester.pump();
      bus.stopEffects(eventId: 'cast');
      await tester.pump();
      expect(channels, hasLength(5));
      expect(channels.every((p) => p.state == PlayerState.playing), isTrue);
      expect(channels.every((p) => p.resumes == 1), isTrue);
      bus.dispose();
      bus.stopEffects();
      await tester.pump();
      expect(channels.every((p) => p.closed == 1), isTrue);
    },
  );

  testWidgets('Una decodifica tardiva non riparte dopo la chiusura del Fight', (
    tester,
  ) async {
    final pending = Completer<void>();
    final channel = _Recorder()..loading = pending;
    final bus = FightSound(
      settings: FightSettings(),
      createPlayer: () => channel,
    );
    bus.enable();
    await tester.pump();
    expect(channel.paths, hasLength(1));
    bus.dispose();
    pending.complete();
    await tester.pump();
    expect(channel.resumes, 0);
    expect(channel.closed, 1);
  });

  testWidgets('Il backend mancante lascia proseguire il Fight', (tester) async {
    final bus = FightSound(
      settings: FightSettings(),
      createPlayer: () => throw UnsupportedError('audio'),
    );
    bus.enable();
    bus.play('hit');
    await tester.pump();
    bus.dispose();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Senza plugin installato il flusso di gioco continua', (
    tester,
  ) async {
    final s = FightSettings();
    final bus = FightSound(settings: s);
    bus.enable();
    bus.play('shield');
    await tester.pump();
    bus.dispose();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  test(
    'Una prova più veloce dello storage rispetta la selezione manuale',
    () async {
      SharedPreferences.setMockInitialValues({
        FightSettings.key: jsonEncode({'profile': 'balanced', 'manual': true}),
      });
      final s = FightSettings();
      s.probeResult(Detail.full, '14 ms');
      await s.load();
      expect(s.detail, Detail.balanced);
      expect(s.benchmark, '14 ms');
      s.select(null);
      expect(s.detail, Detail.full);
    },
  );
}
