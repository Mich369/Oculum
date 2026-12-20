import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/demo.dart' hide main;
import 'package:oculum/fight/finishes.dart';
import 'package:oculum/fight/element_sound.dart';
import 'package:oculum/fight/motion.dart';
import 'package:oculum/fight/resolution.dart';
import 'package:oculum/fight/settings.dart';
import 'package:oculum/fight/stage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const receipt = {'targetDownedByHit': true, 'hpLost': 9};
  FightBeat read([Map changes = const {}]) => FightBeat.read({
    'id': 'probe',
    'status': 'resolved',
    'sourceTag': 'a',
    'targetTag': 'b',
    'attack': 19,
    'outcome': 'full',
    'element': 'fisico_taglio',
    'damageReceipt': receipt,
    ...changes,
  })!;

  test(
    'La lama di una vecchia scheda mantiene suono, inchiostro e taglio finale',
    () {
      for (final key in [
        'Tagliente',
        'fisico_tagliente',
        'taglio',
        'Lama',
        'cutting',
        'slash',
        'blade',
        'slashing',
        'lacerazione',
      ]) {
        final hit = read({'element': key});
        expect(hit.element, key);
        expect(elementSound(hit.element), 'el_taglio', reason: key);
        expect(fightElement(hit), 'taglio', reason: key);
        expect(finishKind(hit), FinishKind.cut, reason: key);
      }
      expect(
        finishKind(read({'element': 'nebbia tagliente'})),
        FinishKind.veil,
      );
      expect(elementSound('../tagliente'), isNull);
    },
  );

  test('Il colpo deve avere una ricevuta valida di danno alla Vita', () {
    expect(read().downedByHit, isTrue);
    for (final changes in [
      {'status': 'pending'},
      {
        'damageReceipt': {'hpLost': 9},
      },
      {
        'damageReceipt': {'targetDownedByHit': true, 'shieldLost': 9},
      },
      {
        'damageDisplayImpact': {'hpLost': 0},
      },
      {'friendlyFireDowned': true},
      {'outcome': 'avoided'},
      {'immune': true},
    ]) {
      expect(read(changes).downedByHit, isFalse, reason: changes.toString());
    }
    expect(finishKind(read()), FinishKind.cut);
    expect(finishKind(read({'element': 'fisico'})), FinishKind.veil);
    expect(finishKind(null), FinishKind.veil);
  });

  testWidgets(
    'Taglio a 45 gradi, due metà indipendenti e infine solo il sigillo',
    (t) async {
      final clock = AnimationController(vsync: t, value: .21);
      final run = FinishRun(clock, 0, FinishKind.cut, read());
      const face = ValueKey('painted_face');
      await t.pumpWidget(
        Center(
          child: SizedBox(
            width: 252,
            height: 200,
            child: FallenToken(
              run: run,
              radius: 100,
              tint: mint,
              bearing: 0,
              detail: Detail.full,
              child: const ColoredBox(key: face, color: Colors.green),
            ),
          ),
        ),
      );
      final portrait = find.byKey(face);
      expect(portrait, findsNWidgets(2));
      final pieces = t
          .widgetList<ClipPath>(find.byType(ClipPath))
          .map((clip) => clip.clipper!.getClip(const Size(252, 200)))
          .toList();
      expect(pieces, hasLength(2));
      for (final x in [-50.0, 0.0, 50.0]) {
        final along = Offset(126 + x, 100 + x);
        for (final (i, side) in [-1, 1].indexed) {
          final p = along + Offset(0, side * 1.5);
          expect(pieces[i].contains(p), isTrue);
          expect(pieces[1 - i].contains(p), isFalse);
        }
      }
      clock.value = .35;
      await t.pump();
      final offset = t.getCenter(portrait.first) - t.getCenter(portrait.last);
      expect(offset.dx, greaterThan(30));
      expect(offset.dy, lessThan(-30));
      clock.value = .99;
      await t.pump();
      expect(portrait, findsNothing);
      expect(find.byKey(const ValueKey('eiva_memorial')), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
      clock.dispose();
    },
  );

  for (final flame in [true, false]) {
    testWidgets(
      'Un solo piano, esito e dadi coerenti, salto orizzontale $flame',
      (t) async {
        SharedPreferences.setMockInitialValues({});
        await fightSettings.load();
        fightSettings
          ..motion = true
          ..flame = flame;
        t.view.physicalSize = const Size(844, 390);
        t.view.devicePixelRatio = 1;
        final cues = <String>[];
        Widget body(List<FightBeat> events) => MaterialApp(
          home: EivaStage(
            actors: cast([]),
            events: events,
            active: '5',
            round: 1,
            demo: true,
            onTap: (_) {},
            onCue: cues.add,
          ),
        );
        final both = [sequence[4], sequence[2]];
        await t.pumpWidget(body([]));
        await t.pumpWidget(body(both));
        await t.pump();
        expect(find.byType(FlightLayer), findsOneWidget);
        expect(
          (t.widget<FlightLayer>(find.byType(FlightLayer)).data as FlightBatch)
              .effects,
          hasLength(2),
        );
        await t.pump(const Duration(milliseconds: 1700));
        expect(find.text('Anfora infranta'), findsOneWidget);
        expect(find.text('Fauci a spirale'), findsNothing);
        final played = cues.length;
        await t.tap(find.byTooltip('Salta effetti'));
        await t.pump();
        expect(find.byType(FlightLayer), findsNothing);
        await t.pump(const Duration(seconds: 3));
        expect(find.text('Anfora infranta'), findsOneWidget);
        expect(cues, hasLength(played));
        await t.pumpWidget(const SizedBox.shrink());
        expect(t.binding.transientCallbackCount, 0);
      },
    );
  }

  final sounds = <String>[];
  Widget scene(
    List<FightBeat> events, {
    bool dead = false,
    bool down = false,
    bool hidden = false,
    String? finalHit = 'probe',
  }) => MaterialApp(
    home: EivaStage(
      actors: [
        const Fighter(
          id: 'a',
          name: 'Polpo',
          team: 'A',
          teamName: 'Fronde',
          color: mint,
        ),
        if (!hidden)
          Fighter(
            id: 'b',
            name: 'Voragill',
            team: 'B',
            teamName: 'Abisso',
            color: coral,
            dead: dead,
            downed: down,
            condition: dead
                ? 'Morto'
                : down
                ? 'A terra'
                : '',
            canAct: !down && !dead,
            hp: dead || down ? 0 : 9,
            finalHitId: dead ? finalHit : null,
          ),
      ],
      active: 'a',
      round: 1,
      events: events,
      onTap: (_) {},
      onCue: sounds.add,
      demo: true,
    ),
  );
  final cut = find.byKey(const ValueKey('eiva_finish_cut'));
  final marker = find.byKey(const ValueKey('eiva_memorial'));
  Future<void> start(WidgetTester t) async {
    SharedPreferences.setMockInitialValues({});
    await fightSettings.load();
    fightSettings
      ..motion = true
      ..speed = 1;
    sounds.clear();
    await t.pumpWidget(scene([]));
  }

  testWidgets(
    'I tiri contro la morte precedono il taglio. Nessun replay al rientro',
    (t) async {
      await start(t);
      final hit = [read()];
      await t.pumpWidget(scene(hit, down: true));
      await t.pump(const Duration(seconds: 3));
      expect(find.text('A terra'), findsOneWidget);
      expect(cut, findsNothing);
      expect(sounds.where((s) => s.startsWith('finish')), isEmpty);
      await t.pumpWidget(scene(hit, dead: true));
      expect(cut, findsOneWidget);
      await t.pump(const Duration(milliseconds: 600));
      await t.pumpWidget(scene(hit, dead: true));
      await t.pump(const Duration(seconds: 2));
      expect(cut, findsNothing);
      expect(marker, findsOneWidget);
      await t.pumpWidget(scene(hit, hidden: true));
      await t.pumpWidget(scene(hit, dead: true));
      expect(marker, findsOneWidget);
      expect(sounds.where((s) => s == 'finish_cut'), hasLength(1));
      expect(sounds.where((s) => s == 'hit'), hasLength(1));
      await t.pumpWidget(scene(hit));
      expect(marker, findsNothing);
    },
  );
  testWidgets(
    'Un risveglio ritira il vecchio colpo, e la fuga non è una morte',
    (t) async {
      await start(t);
      final hit = [read()];
      await t.pumpWidget(scene(hit, down: true));
      await t.pumpWidget(scene(hit));
      await t.pumpWidget(scene(hit, dead: true));
      expect(cut, findsNothing);
      await t.pumpWidget(scene(hit, hidden: true));
      await t.pump(const Duration(seconds: 4));
      expect(sounds, isEmpty);
      expect(marker, findsNothing);
    },
  );
  testWidgets('Il taglio attende due scudi prima di incidere il ritratto', (
    t,
  ) async {
    await start(t);
    final hit = [
      read({
        'damageReceipt': {...receipt, 'oculumShieldLost': 7, 'shieldLost': 5},
        'damageDisplayImpact': {
          'oculumShieldBroken': true,
          'shieldBroken': true,
        },
      }),
    ];
    await t.pumpWidget(scene(hit, dead: true));
    await t.pump(const Duration(milliseconds: 1650));
    expect(sounds, containsAllInOrder(['ward', 'break', 'shield', 'shatter']));
    expect(sounds, isNot(contains('finish_cut')));
    await t.pump(const Duration(milliseconds: 185));
    expect(sounds, containsAllInOrder(['hit', 'finish_cut']));
    await t.pump(const Duration(milliseconds: 500));
    expect(cut, findsOneWidget);
    await t.tap(find.byTooltip('Salta effetti'));
    await t.pump();
    expect(marker, findsOneWidget);
    expect(cut, findsNothing);
  });
  testWidgets('Niente animazione se disabilitata o al primo snapshot', (
    t,
  ) async {
    await start(t);
    fightSettings.motion = false;
    await t.pumpWidget(scene([read()], dead: true));
    expect(marker, findsOneWidget);
    expect(cut, findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
    fightSettings.motion = true;
    sounds.clear();
    await t.pumpWidget(scene([read()], dead: true));
    expect(cut, findsNothing);
    expect(marker, findsOneWidget);
    expect(sounds, isEmpty);
  });

  for (final detail in Detail.values) {
    testWidgets('Sette famiglie di finali a 320 px ${detail.name}', (t) async {
      t.view.physicalSize = const Size(320, 590);
      t.view.devicePixelRatio = 1;
      await start(t);
      fightSettings.detail = detail;
      for (final (i, id) in [
        'taglio',
        'contundente',
        'gelo',
        'perforante',
        'fuoco',
        'fulmine',
        'oscuro',
      ].indexed) {
        final hit = read({'element': id, 'id': 'fin$i'});
        await t.pumpWidget(scene([]));
        await t.pumpWidget(scene([hit], dead: true, finalHit: hit.id));
        expect(
          find.byKey(ValueKey('eiva_finish_${FinishKind.values[i].name}')),
          findsOneWidget,
        );
        for (final ms in [1000, 190, 240, 300, 800]) {
          await t.pump(Duration(milliseconds: ms));
          expect(t.takeException(), isNull);
        }
        expect(marker, findsOneWidget);
      }
      expect(sounds.where((s) => s.startsWith('finish')), hasLength(7));
      expect(sounds.where((s) => s.startsWith('finish')).toSet(), hasLength(7));
      await t.pumpWidget(const SizedBox.shrink());
      expect(t.binding.transientCallbackCount, 0);
    });
  }
}
