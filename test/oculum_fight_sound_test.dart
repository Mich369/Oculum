import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/element_sound.dart';
import 'package:oculum/fight/finishes.dart';
import 'package:oculum/fight/resolution.dart';
import 'package:oculum/fight/settings.dart';
import 'package:oculum/fight/sound.dart';
import 'package:oculum/fight/stage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Player extends Fake implements AudioPlayer {
  final paths = <String>[];
  int starts = 0;
  bool failVolume = false;
  double volumeValue = 0;
  Completer<void>? loading, acknowledgement;
  @override
  PlayerState state = PlayerState.stopped;

  @override
  Future<void> setSource(Source source) async {
    paths.add(source is AssetSource ? source.path : (source as UrlSource).url);
    await loading?.future;
  }

  @override
  Future<void> setReleaseMode(ReleaseMode releaseMode) async {}
  @override
  Future<void> setVolume(double volume) async {
    if (failVolume) throw StateError('volume unavailable');
    volumeValue = volume;
  }

  @override
  Future<void> resume() async {
    starts++;
    state = PlayerState.playing;
    await acknowledgement?.future;
  }

  @override
  Future<void> pause() async => state = PlayerState.paused;
  @override
  Future<void> stop() async => state = PlayerState.stopped;
  @override
  Future<void> dispose() async => state = PlayerState.disposed;
}

class _Desk {
  final settings = FightSettings();
  final channels = <_Player>[];
  late final bus = FightSound(
    settings: settings,
    createPlayer: () {
      final p = _Player();
      channels.add(p);
      return p;
    },
  );
  _Player get music => channels.first;
  _Player get fx => channels.last;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'La route nascosta prima del primo gesto resta muta quando il dispositivo riprende',
    (t) async {
      final d = _Desk();
      addTearDown(d.bus.dispose);
      d.bus.setVisible(false);
      d.bus.enable();
      d.bus.play('turn');
      d.bus.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await t.pump();
      expect(d.channels, isEmpty);
      d.bus.didChangeAppLifecycleState(AppLifecycleState.paused);
      d.bus.setVisible(true);
      await t.pump();
      expect(d.channels, isEmpty);
      d.bus.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await t.pump();
      expect(d.channels, hasLength(1));
      expect(d.music.starts, 1);
      d.bus.play('finish_frost', eventId: 'death:a');
      await t.pump();
      d.bus.setVisible(false);
      d.bus.play('el_fango');
      d.settings.apply(() => d.settings.track = 'ombra');
      await t.pump();
      expect(d.channels, hasLength(2));
      expect(d.music.state, PlayerState.paused);
      expect(d.fx.state, PlayerState.stopped);
      d.bus.setVisible(true);
      await t.pump();
      expect(d.music.paths.last, endsWith('fight/ombra.mp3'));
      expect(d.music.state, PlayerState.playing);
      expect(d.fx.starts, 1);
      expect(d.fx.state, PlayerState.stopped);
    },
  );

  testWidgets(
    'Il volume può cambiare durante la decodifica senza riscaricare il suono',
    (t) async {
      final d = _Desk();
      addTearDown(d.bus.dispose);
      d.bus.enable();
      d.bus.play('el_cura', eventId: 'help');
      final gate = d.fx.loading = Completer<void>();
      await t.pump();
      d.settings.apply(() => d.settings.fx = .25);
      gate.complete();
      await t.pump();
      expect(d.fx.volumeValue, .25 * d.settings.volume);
      expect(d.fx.paths, hasLength(1));
      expect(d.fx.starts, 1);
    },
  );

  testWidgets(
    'Salta e pausa fermano il player mentre la conferma di avvio è pendente',
    (t) async {
      final d = _Desk();
      addTearDown(d.bus.dispose);
      d.bus.enable();
      final gate = d.music.acknowledgement = Completer<void>();
      d.bus.play('beam', eventId: 'a');
      d.fx.acknowledgement = gate;
      await t.pump();
      expect(d.fx.state, PlayerState.playing);
      d.bus.stopEffects(eventId: 'a');
      await t.pump();
      expect(d.fx.state, PlayerState.stopped);
      expect(d.music.state, PlayerState.playing);
      d.bus.didChangeAppLifecycleState(AppLifecycleState.hidden);
      await t.pump();
      expect(d.music.state, PlayerState.paused);
      gate.complete();
      await t.pump();
      expect(d.fx.starts, 1);
      expect(d.music.starts, 1);
      expect(d.fx.state, PlayerState.stopped);
      expect(d.music.state, PlayerState.paused);
    },
  );

  testWidgets(
    'Un errore del mixer non lascia musica o effetti attivi sulla route nascosta',
    (t) async {
      final d = _Desk();
      addTearDown(d.bus.dispose);
      d.bus.enable();
      d.bus.play('ward');
      await t.pump();
      for (final c in d.channels) {
        expect(c.state, PlayerState.playing);
        c.failVolume = true;
      }
      d.settings.apply(() => d.settings.volume = .45);
      await t.pump();
      d.bus.setVisible(false);
      await t.pump();
      for (final c in d.channels) {
        expect(c.state, isNot(PlayerState.playing));
      }
    },
  );

  testWidgets(
    'Tutti gli elementi, i finali e le tecniche raggiungono il mixer anche con profilo ridotto',
    (t) async {
      final d = _Desk();
      addTearDown(d.bus.dispose);
      d.settings.motion = false;
      d.settings.speed = 3;
      d.bus.enable();
      await t.pump();
      final effects = <String>{
        for (final kind in FinishKind.values) kind.cue,
        for (final strike in Strike.values) strike.name,
      };
      for (final cue in elementSounds) {
        final healing = cue == 'el_cura';
        final beat = FightBeat(
          id: cue,
          from: 'a',
          to: 'b',
          element: cue.substring(3),
          kind: healing ? Strike.heal : Strike.magic,
          contact: healing ? Contact.effect : Contact.hit,
          hp: healing ? 0 : 1,
          healed: healing ? 1 : 0,
        );
        final files = soundCues(beat).map((c) => c.file);
        expect(files, contains(cue));
        effects.addAll(files);
      }
      for (final cue in effects) {
        d.bus.play(cue, eventId: cue);
        await t.pump();
      }
      final played = d.channels.skip(1).expand((c) => c.paths);
      expect(played, hasLength(effects.length));
      for (final cue in effects) {
        expect(played, contains(endsWith('fight/$cue.mp3')));
      }
      expect(d.channels, hasLength(5));
    },
  );

  testWidgets(
    'Un errore tardivo di decodifica dopo la chiusura libera il player',
    (t) async {
      final d = _Desk();
      d.bus.enable();
      d.bus.play('finish_lightning', eventId: 'death:a');
      final gate = d.fx.loading = Completer<void>();
      await t.pump();
      expect(d.fx.paths, hasLength(1));
      d.bus.dispose();
      gate.completeError(StateError('decoder failed'));
      await t.pump();
      expect(d.fx.starts, 0);
      expect(d.channels.every((p) => p.state == PlayerState.disposed), isTrue);
    },
  );

  testWidgets(
    'Con raffiche a 3× e bersagli scomparsi restano soltanto i cue più recenti e visibili',
    (t) async {
      final d = _Desk();
      addTearDown(d.bus.dispose);
      d.settings.speed = 3;
      d.bus.enable();
      final pending = Completer<void>();
      for (var i = 0; i < 4; i++) {
        d.bus.play('beam', eventId: 'old-$i');
        d.fx.loading = pending;
      }
      await t.pump();
      for (var i = 0; i < 40; i++) {
        d.bus.play('el_gelo', eventId: 'new-$i');
      }
      d.bus.stopEffects(eventId: 'new-38');
      d.bus.stopEffects(eventId: 'new-39');
      pending.complete();
      await t.pump();
      expect(d.channels, hasLength(5));
      expect(d.channels.map((p) => p.starts), [1, 1, 1, 0, 0]);
      expect(d.channels[1].paths.last, endsWith('fight/el_gelo.mp3'));
      expect(d.channels[2].paths.last, endsWith('fight/el_gelo.mp3'));
      d.bus.stopEffects();
      await t.pump();
      expect(
        d.channels.skip(1).every((p) => p.state == PlayerState.stopped),
        isTrue,
      );
      expect(d.music.state, PlayerState.playing);
    },
  );
}
