import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_alert_dialogue.dart';
import 'package:oculum_rl/game/oculum_lite_audio.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';
import 'package:oculum_rl/widgets/oculum_lite_alert_subtitle.dart';

Iterable<LiteAlertCall> _calls(List<List<Object?>> cues, {double time = 5}) {
  final run = LiteRun(
    seed: 251,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
  )..time = time;
  final snapshot = run.toJson(includeEffects: true);
  snapshot['alertSignals'] = {'room': run.inputArena, 'cues': cues};
  return LiteRun.fromJson(snapshot).alertCalls;
}

LiteAlertDialogue _line({
  LiteEnemyKind? enemy,
  LiteHero? hero,
  bool fiveFlames = false,
}) => liteAlertDialogue(
  _calls([
    [1, 4.0, enemy?.name, hero?.name, fiveFlames, null],
  ]).single,
)!;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('each playable and encounter creature has a named dialogue cue', () {
    for (final hero in LiteHero.values) {
      final line = _line(hero: hero);
      expect(line.speaker, isNotEmpty);
      expect(line.text, isNotEmpty);
      expect(line.hostile, isFalse);
    }
    for (final enemy in LiteEnemyKind.values) {
      final line = _line(enemy: enemy);
      expect(line.speaker, enemy.label);
      expect(line.text, isNotEmpty);
      expect(line.hostile, isTrue);
    }
  });

  test('only playable bandits use the supplied voices for party alerts', () {
    const allowed = {
      LiteHero.scostubandito: LiteBanditVoice.scostubandito,
      LiteHero.granScostumato: LiteBanditVoice.granScostumato,
    };
    for (final hero in LiteHero.values) {
      expect(_line(hero: hero).voice, allowed[hero], reason: hero.name);
    }
    for (final enemy in LiteEnemyKind.values) {
      expect(_line(enemy: enemy).voice, isNull, reason: enemy.name);
    }
    for (final mirror in [
      LiteEnemyKind.luce,
      LiteEnemyKind.ombra,
      LiteEnemyKind.ecoSpeculare,
    ]) {
      for (final hero in LiteHero.values) {
        expect(
          _line(enemy: mirror, hero: hero).voice,
          isNull,
          reason: hero.name,
        );
      }
    }
  });

  test('canonical Italian, creature roars and knowledgeable mirrors', () {
    expect(_line(hero: LiteHero.evasore).text, 'ops, mi avete visto eheh');
    expect(
      _line(hero: LiteHero.ashley).text,
      'non mi giudicate debole solo per la mia età!',
    );
    expect(
      _line(enemy: LiteEnemyKind.eliteSolare).text,
      'Che il Sole illumini la vostra via',
    );
    expect(
      _line(enemy: LiteEnemyKind.scostubandito).text,
      'Hey stronzo ti faccio rigirare il culo!',
    );
    expect(
      _line(hero: LiteHero.granScostumato).text,
      'Hey non romperti subito',
    );
    final small = _line(enemy: LiteEnemyKind.demoneMinore);
    final large = _line(enemy: LiteEnemyKind.demoneIntermedio);
    expect(small.voice, isNull);
    expect(large.voice, isNull);
    expect(small.sound, isNot(large.sound));
    final devil = _line(enemy: LiteEnemyKind.diavolo);
    final flames = _line(enemy: LiteEnemyKind.diavolo, fiveFlames: true);
    expect(devil.voice, isNull);
    expect(flames.voice, isNull);
    expect(flames.text, contains('stronzo'));
    expect(flames.sound, isNot(devil.sound));

    final lunarGuardian = _line(enemy: LiteEnemyKind.guardianoLunare);
    expect(lunarGuardian.sound, LiteAlertSound.lunare);
    expect(lunarGuardian.voice, isNull);
    expect(lunarGuardian.text, isNotEmpty);

    final echo = _line(enemy: LiteEnemyKind.ombra, hero: LiteHero.ashley);
    expect(echo.speaker, LiteEnemyKind.ombra.label);
    expect(echo.sound, LiteAlertSound.ombra);
    expect(echo.voice, isNull);
    expect(_line(enemy: LiteEnemyKind.demoneMaggiore).voice, isNull);
    expect(echo.text, _line(hero: LiteHero.ashley).text);
  });

  test(
    'all original cue WAVs are bundled, nonempty and individually voiced',
    () async {
      final lengths = <int>{};
      for (final cue in LiteAlertSound.values) {
        final wav = await rootBundle.load(
          'assets/oculum/lite/audio/${cue.asset}.wav',
        );
        final header = String.fromCharCodes(
          wav.buffer.asUint8List(wav.offsetInBytes, 4),
        );
        expect(header, 'RIFF');
        expect(wav.getUint16(22, Endian.little), 1);
        expect(wav.lengthInBytes, inInclusiveRange(6000, 55000));
        lengths.add(wav.lengthInBytes);
      }
      expect(lengths.length, greaterThan(20));
    },
  );

  test('the voice assets are exactly the three supplied MP3s', () async {
    const prefix = 'assets/oculum/lite/audio/';
    final assetManifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final bundle = assetManifest.listAssets();
    expect(
      bundle.where((asset) => asset.startsWith('${prefix}alert-lines/')),
      isEmpty,
    );
    expect(
      bundle.where(
        (asset) => asset.startsWith(prefix) && asset.endsWith('.mp3'),
      ),
      unorderedEquals(
        LiteBanditVoice.values.map((voice) => '$prefix${voice.asset}'),
      ),
    );
    for (final voice in LiteBanditVoice.values) {
      final mp3 = await rootBundle.load('$prefix${voice.asset}');
      expect(mp3.lengthInBytes, greaterThan(1000), reason: voice.asset);
    }
  });

  test(
    'subtitles follow a playing line without interrupting or overlapping it',
    () {
      final heard = <LiteAlertDialogue>[];
      var clock = Duration.zero;
      var speaking = true;
      final presenter = LiteAlertPresenter(
        play: heard.add,
        stop: () {},
        speaking: () => speaking,
        clock: () => clock,
      );
      addTearDown(presenter.dispose);
      final session = Object();

      void update(Iterable<LiteAlertCall> calls) => presenter.receive(
        calls,
        time: 5,
        session: session,
        scene: 'stage-0',
        viewerId: 0,
        playing: true,
      );

      update(
        _calls([
          [1, 4.7, null, 'ashley', false, 0],
        ]),
      );
      expect(presenter.value?.speaker, 'Ashley');

      clock = const Duration(milliseconds: 4000);
      update(
        _calls([
          [2, 4.9, 'diavolo', null, false, null],
        ]),
      );
      expect(presenter.value?.speaker, 'Ashley');
      expect(heard, hasLength(1));

      speaking = false;
      update(const []);
      expect(presenter.value?.speaker, LiteEnemyKind.diavolo.label);
      expect(heard, hasLength(2));
    },
  );

  test('the muted alert mixer leaves the subtitle available', () {
    final audio = OculumLiteAudio()..muted = true;
    addTearDown(audio.dispose);
    final presenter = LiteAlertPresenter(
      play: audio.playAlert,
      stop: audio.stopAlert,
      speaking: () => audio.alertSpeaking,
    );
    addTearDown(presenter.dispose);
    presenter.receive(
      _calls([
        [1, 4.7, 'demoneMinore', null, false, null],
      ]),
      time: 5,
      session: 'muted',
      viewerId: 0,
      playing: true,
    );
    expect(audio.alertSpeaking, isFalse);
    expect(presenter.value?.speaker, LiteEnemyKind.demoneMinore.label);
  });

  test('audience, age, pacing and duplicated co-op snapshots', () {
    final heard = <LiteAlertDialogue>[];
    var stops = 0;
    var clock = Duration.zero;
    final presenter = LiteAlertPresenter(
      play: heard.add,
      stop: () => stops++,
      clock: () => clock,
    );
    addTearDown(presenter.dispose);
    final session = Object();
    final records = <List<Object?>>[
      [1, 1.5, 'baghest', null, false, null],
      [2, 4.7, null, 'duplicatore', false, 20],
      [3, 4.8, 'forestDemon', null, false, null],
      [4, 4.9, null, 'ashley', false, 10],
    ];
    void update({bool playing = true, String scene = 'stage-0'}) {
      presenter.receive(
        _calls(records),
        time: 5,
        session: session,
        scene: scene,
        viewerId: 10,
        playing: playing,
      );
    }

    update();
    expect(heard.map((x) => x.speaker), ['Ashley']);
    update();
    expect(heard, hasLength(1));
    clock += const Duration(seconds: 4);
    update();
    expect(heard.map((x) => x.speaker), ['Ashley', 'Forest Demon']);
    update();
    expect(heard, hasLength(2));
    update(playing: false);
    expect(presenter.value, isNull);
    expect(stops, 1);
    update(scene: 'stage-1');
    expect(presenter.value, isNull);
    expect(heard, hasLength(2));
  });

  testWidgets(
    'mobile subtitle preserves exact text and leaves controls usable',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(350, 660);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final presenter = LiteAlertPresenter(play: (_) {}, stop: () {});
      addTearDown(presenter.dispose);
      var attacks = 0;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(1.75)),
            child: child!,
          ),
          home: Scaffold(
            body: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OculumLiteAlertSubtitle(presenter: presenter),
                Center(
                  child: TextButton(
                    onPressed: () => attacks++,
                    child: const Text('Attacca'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      presenter.receive(
        _calls([
          [1, 4.8, null, 'ashley', false, 0],
        ]),
        time: 5,
        session: 'simulated',
        viewerId: 0,
        playing: true,
      );
      await tester.pump();
      expect(find.text('Ashley'), findsOneWidget);
      expect(
        find.text('non mi giudicate debole solo per la mia età!'),
        findsOneWidget,
      );
      await tester.tap(find.text('Attacca'));
      expect(attacks, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
