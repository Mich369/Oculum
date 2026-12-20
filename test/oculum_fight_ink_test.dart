import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/bezel.dart';
import 'package:oculum/fight/field_ink.dart';
import 'package:oculum/fight/motion.dart';
import 'package:oculum/fight/resolution.dart';
import 'package:oculum/fight/settings.dart';
import 'package:oculum/fight/stage.dart';
import 'package:shared_preferences/shared_preferences.dart';

const members = [
  Fighter(
    id: 'a',
    name: 'Fiamma',
    team: 'A',
    teamName: 'Ambra',
    color: coral,
    hp: 24,
    maxHp: 35,
  ),
  Fighter(
    id: 'b',
    name: 'Nube',
    team: 'B',
    teamName: 'Oceano',
    color: cyan,
    hp: 31,
    maxHp: 50,
  ),
  Fighter(
    id: 'c',
    name: 'Giada',
    team: 'B',
    teamName: 'Oceano',
    color: cyan,
    hp: 40,
    maxHp: 55,
  ),
  Fighter(id: 'd', name: 'Mora', team: 'C', teamName: 'Notte', color: purple),
  Fighter(
    id: 'e',
    name: 'Vento',
    team: 'N',
    teamName: 'Senza fazione',
    color: ivory,
    neutral: true,
  ),
];

Widget stage(
  FightSettings? prefs, {
  bool open = true,
  String key = 'current',
  VoidCallback? shared,
  List<Fighter> actors = members,
  ValueChanged<Fighter>? tap,
  bool due = false,
  List<FightBeat> events = const [],
}) => MaterialApp(
  theme: ThemeData.dark(),
  home: Scaffold(
    body: EivaStage(
      actors: actors,
      active: 'a',
      round: 2,
      viewerTeam: 'A',
      inkScope: key,
      teamInkKey: (id) => 'scope$id',
      previewSettings: prefs,
      openEditor: open,
      onCue: (_) {},
      onTap: tap ?? (_) {},
      setBackdrop: shared,
      actions: const Text('Rispondi alla richiesta'),
      reactionDue: due,
      events: events,
    ),
  ),
);

Future<void> use(WidgetTester t, String key) async {
  final f = find.byKey(ValueKey(key));
  expect(f, findsOneWidget);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void layout(WidgetTester t, Size size) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'Persiste solo la vista locale, mantiene il colore singolo e le opzioni precedenti',
    () async {
      SharedPreferences.setMockInitialValues({
        FightSettings.key: jsonEncode({
          'motion': false,
          'field': 'colour',
          'tint': 0xff620980,
          'track': 'ombra',
          'volume': .36,
          'flame': false,
          'speed': 1.5,
        }),
      });
      final s = FightSettings();
      await s.load();
      expect(s.look('a').empty, isTrue);
      const cold = InkRamp(
        Color(0xff04aaff),
        Color(0xff03cdab),
        flow: InkFlow.horizontal,
        strength: .34,
      );
      const night = InkRamp(
        Color(0xff010203),
        Color(0xff000001),
        flow: InkFlow.radial,
      );
      expect(night.caption.computeLuminance(), greaterThan(.255));
      s.setLook(
        'first',
        const FieldInk().team('team1', cold).field(night, 'monster'),
      );
      s.setLook('other', const FieldInk().team('team2', night));
      await Future<void>.delayed(Duration.zero);
      final copy = FightSettings();
      await copy.load();
      expect(copy.look('first').base, night);
      expect(copy.look('first').teams, {'team1': cold});
      expect(copy.look('first').source, 'monster');
      expect(copy.look('other').teams, {'team2': night});
      expect(copy.look('other').source, isNull);
      expect(copy.look('third').empty, isTrue);
      expect(copy.motion, isFalse);
      expect(copy.flame, isFalse);
      expect(copy.tint.toARGB32(), 0xff620980);
      expect(copy.volume, .36);
      expect(copy.speed, 1.5);
      expect(copy.track, 'ombra');
      expect((await SharedPreferences.getInstance()).getKeys(), {
        FightSettings.key,
      });
    },
  );

  test(
    'Un colore corrotto non cancella la vista valida né le impostazioni del Fight',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        FightSettings.key,
        jsonEncode({
          'track': 'assedio',
          'volume': .20,
          'inks': jsonEncode({
            'first': {
              'source': 'other',
              'teams': {
                'bad': ['z', 2, 1, 1],
                'negative': [-1, 0, 0, 20],
                'range': [2, 4, 0, 910],
                'flow': [5, 2, 4, 100],
                'ok': [0x00010203, 1, 0, 75],
              },
            },
            'second': 42,
          }),
        }),
      );
      final s = FightSettings();
      await s.load();
      expect(s.track, 'assedio');
      expect(s.look('first').source, isNull);
      expect(s.look('first').teams.keys, ['ok']);
      expect(s.look('first').teams['ok']!.first.toARGB32(), 0xff010203);
      expect(s.look('second').empty, isTrue);
      expect(s.volume, .2);
      await prefs.setString(
        FightSettings.key,
        jsonEncode({'track': 'rame', 'inks': '{bad...'}),
      );
      final corrupt = FightSettings();
      await corrupt.load();
      expect(corrupt.track, 'rame');
      expect(corrupt.temporary, isFalse);
    },
  );

  testWidgets(
    'Confronta temporaneamente gli originali e torna alla bozza personale',
    (t) async {
      layout(t, const Size(390, 844));
      final prefs = FightSettings();
      var shared = 0;
      await t.pumpWidget(stage(prefs, shared: () => shared++));
      bool painted(int rgb) => t
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => w.foregroundPainter)
          .whereType<TokenBezel>()
          .any((p) => p.ink?.first.toARGB32() == rgb);
      await use(t, 'ink_pair_Iris');
      await use(t, 'ink_team_B');
      await use(t, 'ink_pair_Ambra');
      expect(painted(0xffdba8ff), isTrue);
      expect(painted(0xffffe599), isTrue);
      await use(t, 'ink_compare');
      expect(painted(0xffdba8ff), isFalse);
      expect(painted(0xffffe599), isFalse);
      expect(prefs.look('current').empty, isTrue);
      await use(t, 'ink_return');
      expect(painted(0xffdba8ff), isTrue);
      expect(painted(0xffffe599), isTrue);
      await use(t, 'ink_compare');
      await use(t, 'ink_pair_Marea');
      expect(painted(0xff65f6cf), isTrue);
      await use(t, 'ink_apply');
      expect(shared, 0);
      expect(
        prefs.look('current').teams['scopeA']!.first.toARGB32(),
        0xffdba8ff,
      );
      expect(
        prefs.look('current').teams['scopeB']!.first.toARGB32(),
        0xff65f6cf,
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Lo storico locale raggruppa un trascinamento e scarta il futuro alla modifica',
    (t) async {
      layout(t, const Size(1366, 800));
      final prefs = FightSettings();
      await t.pumpWidget(stage(prefs));
      await use(t, 'ink_pair_Iris');
      final box = t.getRect(find.byKey(const ValueKey('ink_matrix')));
      final pointer = await t.startGesture(box.center);
      await t.pump(const Duration(milliseconds: 150));
      for (var i = 1; i <= 30; i++) {
        await pointer.moveTo(box.center + Offset(i * 3, i * 1.1));
        await t.pump(const Duration(milliseconds: 17));
      }
      await pointer.up();
      await t.pumpAndSettle();
      expect(find.text('#DBA8FF'), findsNothing);
      await use(t, 'ink_undo');
      expect(find.text('#DBA8FF'), findsOneWidget);
      await use(t, 'ink_redo');
      expect(find.text('#DBA8FF'), findsNothing);
      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await t.pumpAndSettle();
      expect(find.text('#DBA8FF'), findsOneWidget);
      await use(t, 'ink_pair_Corallo');
      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.keyY);
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await t.pumpAndSettle();
      expect(find.text('#FF767A'), findsOneWidget);
      await use(t, 'ink_scene_Selva');
      await use(t, 'ink_undo');
      expect(find.text('#FF767A'), findsOneWidget);
      await use(t, 'ink_apply');
      expect(prefs.look('current').teams.keys, ['scopeA']);
      await use(t, 'eiva_team_B');
      expect(
        t.widget<IconButton>(find.byKey(const ValueKey('ink_undo'))).onPressed,
        isNull,
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Due sfumature e il campo cambiano solo in anteprima. I comandi conservano gli attori originali',
    (t) async {
      layout(t, const Size(1366, 768));
      final local = FightSettings();
      int shared = 0;
      Fighter? tapped;
      await t.pumpWidget(
        stage(local, shared: () => shared++, tap: (f) => tapped = f),
      );
      await use(t, 'ink_pair_Iris');
      final bezels = t
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => w.foregroundPainter)
          .whereType<TokenBezel>();
      expect(
        bezels.any((e) => e.ink?.first == const Color(0xffdba8ff)),
        isTrue,
      );
      expect(local.look('current').empty, isTrue);
      await use(t, 'eiva_team_B');
      expect(shared, 0);
      await use(t, 'ink_pair_Ambra');
      await use(t, 'ink_flow_vertical');
      await use(t, 'ink_field');
      await use(t, 'ink_source_colour');
      await use(t, 'ink_pair_Vespro');
      await use(t, 'ink_flow_radial');
      await use(t, 'ink_apply');
      expect(
        local.look('current').teams['scopeA']!.last.toARGB32(),
        0xff4737bc,
      );
      expect(local.look('current').teams['scopeB']!.flow, InkFlow.vertical);
      expect(local.look('current').source, 'colour');
      expect(local.look('current').base!.flow, InkFlow.radial);
      expect(local.look('current').teams, hasLength(2));
      expect(local.look('another').empty, isTrue);
      final previous = local.look('current');
      await use(t, 'eiva_team_B');
      expect(find.textContaining('SOLO PER TE'), findsOneWidget);
      await use(t, 'ink_pair_Iris');
      await use(t, 'ink_apply');
      final next = local.look('current');
      expect(next.teams['scopeA'], previous.teams['scopeA']);
      expect(next.teams['scopeB']!.first.toARGB32(), 0xffdba8ff);
      expect(next.base, previous.base);
      expect(shared, 0);
      await t.tap(
        find.byWidgetPredicate(
          (w) => w is Positioned && w.key == const ValueKey('a'),
        ),
      );
      await t.pumpAndSettle();
      expect(tapped, same(members.first));
      expect(tapped!.color, coral);
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Codice HEX, inversione, campagna cambiata e annullamento non divulgano la bozza',
    (t) async {
      layout(t, const Size(390, 844));
      final l = FightSettings();
      await t.pumpWidget(stage(l));
      await use(t, 'ink_end_1');
      await use(t, 'ink_hex');
      await t.enterText(find.byKey(const ValueKey('ink_hex_text')), 'A6');
      await t.pump();
      expect(
        t
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Conferma'))
            .onPressed,
        isNull,
      );
      await t.enterText(find.byKey(const ValueKey('ink_hex_text')), '#1135de');
      await t.pump();
      await t.tap(find.text('Conferma'));
      await t.pumpAndSettle();
      expect(find.text('#1135DE'), findsOneWidget);
      await t.tap(find.byTooltip('Inverti i colori'));
      await t.pumpAndSettle();
      await use(t, 'ink_apply');
      final saved = l.look('current');
      expect(saved.teams['scopeA']!.first.toARGB32(), 0xff1135de);
      await t.tap(find.byTooltip('Colori del Fight'));
      await t.pumpAndSettle();
      await use(t, 'ink_reset');
      await t.tap(find.byTooltip('Annulla'));
      await t.pumpAndSettle();
      expect(l.look('current'), same(saved));
      await t.tap(find.byTooltip('Colori del Fight'));
      await t.pumpAndSettle();
      await use(t, 'ink_pair_Marea');
      await t.pumpWidget(stage(l, key: 'second'));
      await t.pumpAndSettle();
      expect(find.text('Applica'), findsNothing);
      expect(l.look('second').empty, isTrue);
      expect(l.look('current'), same(saved));
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Una reazione in arrivo resta raggiungibile, la squadra scomparsa sparisce anche dall’editor',
    (t) async {
      layout(t, const Size(390, 844));
      final local = FightSettings();
      await t.pumpWidget(stage(local));
      await use(t, 'd');
      await use(t, 'ink_pair_Corallo');
      await t.pumpWidget(
        stage(local, actors: members.take(3).toList(), due: true),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('ink_team_C')), findsNothing);
      expect(find.text('Notte'), findsNothing);
      expect(find.text('Rispondi alla richiesta'), findsOneWidget);
      expect(find.byKey(const ValueKey('ink_source_colour')), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Schermi stretti, orizzontale, tablet e desktop mantengono Applica e selettore',
    (t) async {
      layout(t, const Size(320, 568));
      final local = FightSettings();
      await t.pumpWidget(stage(local));
      for (final size in const [
        Size(320, 568),
        Size(390, 844),
        Size(640, 360),
        Size(844, 390),
        Size(768, 1024),
        Size(1024, 640),
        Size(1280, 720),
      ]) {
        t.view.physicalSize = size;
        await t.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('ink_apply')).hitTestable(),
          findsOneWidget,
          reason: '$size',
        );
        await use(t, 'ink_field');
        await use(t, 'ink_source_monster');
        await use(t, 'ink_pair_Foresta');
        await use(t, 'ink_team_A');
        expect(t.takeException(), isNull, reason: '$size');
      }
    },
  );

  testWidgets(
    'Un cambio di squadra o scheda chiude solo i dialoghi della vecchia visuale',
    (t) async {
      layout(t, const Size(390, 844));
      final local = FightSettings();
      await t.pumpWidget(stage(local));
      await use(t, 'd');
      await use(t, 'ink_hex');
      await t.enterText(find.byKey(const ValueKey('ink_hex_text')), 'ff5028');
      final sheet = t.element(find.byType(EivaStage));
      showDialog<void>(
        context: sheet,
        builder: (context) => AlertDialog(
          title: const Text('Segnalazione esterna'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Letto'),
            ),
          ],
        ),
      );
      await t.pumpAndSettle();
      await t.pumpWidget(stage(local, actors: members.take(3).toList()));
      await t.pumpAndSettle();
      expect(find.text('Segnalazione esterna'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('ink_hex_text'), skipOffstage: false),
        findsNothing,
      );
      await t.tap(find.text('Letto'));
      await t.pumpAndSettle();
      await use(t, 'ink_hex');
      await t.pumpWidget(stage(local, key: 'second'));
      await t.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('ink_hex_text'), skipOffstage: false),
        findsNothing,
      );
      expect(local.look('current').empty, isTrue);
      expect(local.look('second').empty, isTrue);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('Cambio scheda prima del primo fotogramma del dialogo', (
    t,
  ) async {
    layout(t, const Size(390, 844));
    final local = FightSettings();
    await t.pumpWidget(stage(local));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('ink_hex')));
    await t.pumpWidget(stage(local, key: 'second'));
    await t.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('ink_hex_text'), skipOffstage: false),
      findsNothing,
    );
    expect(find.byType(EivaStage), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  testWidgets('Il selettore rimane utilizzabile con testo ingrandito', (
    t,
  ) async {
    layout(t, const Size(320, 568));
    final local = FightSettings();
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(stage(local));
    for (final size in const [
      Size(320, 568),
      Size(640, 360),
      Size(390, 844),
      Size(1280, 720),
    ]) {
      t.view.physicalSize = size;
      await t.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('ink_apply')).hitTestable(),
        findsOneWidget,
      );
      await use(t, 'ink_field');
      await use(t, 'ink_source_master');
      await use(t, 'ink_pair_Artico');
      await use(t, 'ink_team_A');
      expect(t.takeException(), isNull, reason: '$size');
    }
  });

  testWidgets(
    'Pannello vero del Master visibile anche durante gli effetti con due dadi sul telefono',
    (t) async {
      layout(t, const Size(390, 844));
      await fightSettings.load();
      int shared = 0;
      await t.pumpWidget(stage(null, open: false, shared: () => shared++));
      final hit = FightBeat(
        id: 'm',
        from: 'a',
        to: 'b',
        kind: Strike.magic,
        skill: 'Luce',
        element: 'luce',
        natural: 14,
        attack: 21,
        defenseRoll: 7,
        defense: 10,
        contact: Contact.hit,
        hp: 8,
      );
      await t.pumpWidget(
        stage(null, open: false, shared: () => shared++, events: [hit]),
      );
      await t.pump(const Duration(milliseconds: 95));
      expect(find.byTooltip('Salta effetti'), findsOneWidget);
      expect(find.byTooltip('Colori del Fight'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.tap(find.byTooltip('Colori del Fight'));
      await t.pumpAndSettle();
      await use(t, 'ink_pair_Ambra');
      await use(t, 'ink_apply');
      expect(shared, 0);
      final prefs = await SharedPreferences.getInstance();
      final json = prefs.getString(FightSettings.key)!;
      for (final actor in members) {
        expect(json.contains(actor.name), isFalse);
        expect(json.contains(actor.teamName), isFalse);
      }
      expect(
        fightSettings.look('current').teams['scopeA']!.first.toARGB32(),
        0xffffe599,
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Grafica e suoni, passaggio da tinta unita personale a foto e rilettura',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      layout(t, const Size(390, 844));
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => FilledButton(
                onPressed: () => showFightSettings(context, scope: 'perme'),
                child: const Text('Apri'),
              ),
            ),
          ),
        ),
      );
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap(find.text('Apri'));
      await tap(find.text('Colore'));
      await tap(find.byTooltip('Bosco'));
      expect(fightSettings.look('perme').base?.strength, 1);
      await tap(find.text('Scelta del Master'));
      final master = fightSettings.look('perme');
      await tap(find.text('Mostro più forte'));
      final monster = fightSettings.look('perme');
      final loaded = FightSettings();
      await loaded.load();
      final restored = loaded.look('perme');

      expect(master.base?.strength ?? 0, lessThan(1.0));
      expect(monster.base?.strength ?? 0, lessThan(1.0));
      expect(restored.base?.strength ?? 0, lessThan(1.0));
      expect(restored.source, 'monster');
      expect(loaded.field, 'master');
      expect(loaded.look('other').empty, isTrue);
      await tap(find.byTooltip('Chiudi'));
    },
  );
}
