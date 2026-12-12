import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/pages/oculum_eye_memory_page.dart';
import 'package:oculum/services/oculum_diary_memory.dart';
import 'package:oculum/services/oculum_diary_roles.dart';
import 'package:oculum/services/oculum_diary_knowledge_sync.dart';
import 'package:oculum/widgets/oculum_memory_eye.dart';

void main() {
  const first = DiaryCombatEscape(
    id: 'run-1',
    observer: 'Senka',
    opponentTag: 'npc-a',
    opponentName: 'Volpe',
    opponentFled: true,
    day: 1,
  );
  const second = DiaryCombatEscape(
    id: 'run-2',
    observer: 'Senka',
    opponentTag: 'npc-b',
    opponentName: 'Volpe',
    opponentFled: false,
    day: 1,
  );
  const death = DiaryCombatDeath(
    id: 'death-1',
    killerName: 'Senka',
    victimTag: 'NPC-A',
    victimName: 'Volpe',
    day: 2,
  );
  DiaryMemory sample(bool english) =>
      DiaryMemoryBuilder(english: english).build([
          const DiaryDocument(
            id: 'a',
            author: 'Senka',
            diary: 'Diario',
            title: 'Il patto',
            text: 'Ho incontrato [[png:Arven]] nel [[luogo:Bosco Nero]].',
            day: 3,
          ),
        ], [])
        ..addCombatEscapes([first, second, first], english: english)
        ..addCombatDeaths([death, death], english: english);
  test(
    'Revealed names, private aliases and confirmed deaths survive reopening independently',
    () {
      final m = DiaryMemory({}, [])
        ..addCombatEscapes([
          const DiaryCombatEscape(
            id: 'hidden',
            observer: 'Senka',
            opponentTag: 'npc-a',
            opponentName: '???',
            opponentFled: true,
            day: 1,
          ),
          first,
          second,
        ]);
      const key = 'combat-dead:npc-a';
      expect(m.entities[key]!.name, 'Volpe');
      expect(m.backlinks(key).first.evidence.quote, contains('???'));
      final ledger = DiaryRoleLedger();
      ledger.rename(m.entities[key]!, 'La Rossa', DateTime(2026, 12, 12));
      final reopened = sample(false);
      ledger.apply(reopened);
      expect(reopened.entities[key]!.name, 'La Rossa');
      expect(reopened.entities[key]!.kind, 'dead');
      expect(reopened.entities['combat-dead:npc-b']!.name, 'Volpe');
      final sync = DiaryKnowledgeSync();
      sync.received.add({
        'entityId': key,
        'originalName': 'Volpe',
        'displayName': 'Fox',
        'role': 'enemy',
        'revision': 1,
      });
      sync.apply(reopened);
      expect(reopened.entities[key]!.kind, 'dead');
      expect(reopened.entities['combat-dead:npc-b']!.name, 'Volpe');
    },
  );
  test('A typed note cannot reclassify a confirmed death', () {
    final m = DiaryMemory({}, [])..addCombatDeaths([death]);
    final ledger = DiaryRoleLedger();
    final author = m.entities['character:senka']!;
    expect(
      ledger.change(
        author,
        'party',
        DateTime(2026, 12, 12),
        note: 'Avvistato [[png:Volpe]].',
      ),
      isTrue,
    );
    ledger.apply(m);
    expect(m.entities['combat-dead:npc-a']!.kind, 'dead');
  });
  test(
    'A note containing only punctuation survives reopening without a parsed sentence',
    () {
      final m = sample(false);
      final ledger = DiaryRoleLedger();
      const tag = 'combat-dead:npc-b';
      expect(
        ledger.change(
          m.entities[tag]!,
          'npc',
          DateTime(2026, 12, 12),
          note: '???',
        ),
        isTrue,
      );
      ledger.apply(m);
      ledger.apply(m);
      expect(
        m.backlinks(tag).where((r) => r.evidence.quote == '???'),
        hasLength(1),
      );
    },
  );
  test(
    'Same tag links escape and death without merging namesakes or replaying rewards',
    () {
      final m = sample(true);
      expect(m.entities['combat-dead:npc-a']!.kind, 'dead');
      expect(m.entities['combat-dead:npc-b']!.kind, 'enemy');
      final events = m.backlinks('combat-dead:npc-a');
      expect(events.map((e) => e.state), ['escaped', 'killed']);
      expect(events.last.evidence.quote, contains('final blow'));
      expect(m.backlinks('combat-dead:npc-b').single.state, 'we_escaped');
      expect(
        m.relations.where((r) => r.evidence.document.isFightReceipt),
        hasLength(3),
      );
      expect(
        diaryPublicSheet({
          'eyeMemoryEscapes': [1],
          'eyeMemoryResurrections': [3],
          'resurrectionStoneWindow': {'stoneUseId': 'stone:private'},
          'eyeMemoryDeaths': [2],
          'day': 2,
        }),
        {'day': 2},
      );
      m.addCombatEscapes([first]);
      expect(m.entities['combat-dead:npc-a']!.kind, 'dead');
    },
  );
  const rebirth = {
    'campaignDay': 'town:river:8',
    'at': '2026-12-12T10:20:30',
    'previousLevel': 19,
    'gradePreserved': 2,
  };
  void addCycles(DiaryMemory m, bool english) {
    m.addRebirthHistory(
      history: [
        rebirth,
        {...rebirth, 'at': '2026-12-12T11:00:00', 'calendarDay': 4},
        {...rebirth, 'campaignDay': 'town:9'},
        {...rebirth, 'at': null},
        'legacy',
      ],
      campaign: 'town:river',
      ownerTag: 'owner:1',
      owner: 'Senka',
      english: english,
    );
  }

  test(
    'Rebirth records preserve cycles, language, dates and campaign boundaries',
    () {
      for (final english in [true, false]) {
        final m = DiaryMemory({}, []);
        addCycles(m, english);
        addCycles(m, english);
        final cycles = m
            .backlinks('character:senka')
            .map((r) => r.evidence.document);
        expect(cycles.map((e) => e.day), [0, 4]);
        expect(cycles.every((e) => e.isRebirth && !e.isFightReceipt), isTrue);
        expect(
          cycles.first.text,
          contains(english ? 'level 19' : 'livello 19'),
        );
        expect(cycles.first.text, contains(english ? 'grade 2' : 'Grado 2'));
      }
    },
  );
  test('Negated fights do not erase meetings or reverse a passive death', () {
    Set<String> states(String text) => DiaryMemoryBuilder(english: true)
        .build(
          [
            DiaryDocument(
              id: 'memory',
              author: 'Senka',
              diary: 'Journal',
              title: 'Arven',
              text: text,
              day: 1,
            ),
          ],
          [const DiaryEntity('a', 'Arven', 'npc')],
        )
        .relations
        .where((r) => r.from == 'character:senka' && r.to == 'a')
        .map((r) => r.state)
        .toSet();
    for (final contraction in ["haven't", 'haven’t', "hadn't", 'hadn’t']) {
      expect(states('I $contraction fought [[png:Arven]].'), {'mentioned'});
    }
    expect(states('I met [[png:Arven]] and did not fight him.'), {'met'});
    expect(states('I have never met and fought Arven.'), {'mentioned'});
    expect(states('Arven never fought and fled.'), {'mentioned'});
    expect(states('I fought [[png:Arven]].'), {'fought'});
    expect(states('I killed Arven.'), {'killed'});
    expect(states('Ho ucciso Arven.'), {'killed'});
    expect(states('I was killed by [[png:Arven]].'), {'mentioned'});
    expect(states('Il re è stato ucciso da Arven.'), {'mentioned'});
    expect(states('[[png:Arven]] was killed.'), {'died'});
    expect(states('Arven è morto.'), {'died'});
    expect(states('Arven è stato ucciso.'), {'died'});
    expect(states('Ho incontrato Arven. Lui era morto.'), {'met', 'died'});
    expect(states("Ho incontrato Arven. Lui è fuggito e io l'ho ucciso."), {
      'met',
      'escaped',
      'killed',
    });
    expect(states('Ho incontrato Arven. Lui era ferito e lui era morto.'), {
      'met',
      'injured',
      'died',
    });
    expect(states('I met Arven. He fled and I killed him.'), {
      'met',
      'escaped',
      'killed',
    });
    expect(states('I met Arven. He fled and I killed someone else.'), {
      'met',
      'escaped',
    });
    expect(states('I met Arven. She fled and I killed him.'), {
      'met',
      'escaped',
    });
    expect(states('Ho incontrato Arven. Lui era ferito e lei era morta.'), {
      'met',
      'injured',
    });
    expect(states('Ho incontrato Arven. Lui era ferito e ostile.'), {
      'met',
      'injured',
      'hostile',
    });
    expect(states('I met Arven. He fled and she died.'), {'met', 'escaped'});
    expect(states('Ho incontrato Arven. Lei non era morta, lui era morto.'), {
      'met',
      'mentioned',
    });
    expect(states('Ho incontrato Arven. Lui era ferito e Tom era morto.'), {
      'met',
      'injured',
    });
    expect(states('Ho incontrato Arven. Lui era ferito, e ostile.'), {
      'met',
      'injured',
      'hostile',
    });
    expect(states('I met Arven. He was killed.'), {'met', 'died'});
    expect(states('Arven è riuscita a ucciderla.'), {'mentioned'});
    expect(states('Arven è riuscito a sconfiggerlo.'), {'mentioned'});
    expect(states('Arven sono riuscito a sconfiggerlo.'), {'defeated'});
    expect(states('Sono riuscito a ucciderlo davanti ad Arven.'), {
      'mentioned',
    });
    expect(states('Davanti ad Arven sono riuscito a ucciderlo.'), {
      'mentioned',
    });
    expect(states('Ho incontrato Arven. Sono riuscito a ucciderlo ieri.'), {
      'met',
      'killed',
    });
    expect(
      states(
        'Ho incontrato Arven. Lui è fuggito e sono riuscito ad abbatterlo nel bosco.',
      ),
      {'met', 'escaped', 'felled'},
    );
    expect(states('Ho incontrato Arven. Sono riuscito a sconfiggerlo oggi.'), {
      'met',
      'defeated',
    });
    expect(states('Arven è riuscita ad abbatterla.'), {'mentioned'});
    expect(
      states('Ho incontrato Arven. Lui è fuggito e sono riuscito a ucciderlo.'),
      {'met', 'escaped', 'killed'},
    );
    expect(
      states(
        'Ho incontrato Arven. Lui è fuggito e io sono riuscita ad abbatterlo.',
      ),
      {'met', 'escaped', 'felled'},
    );
    expect(
      states(
        'Ho incontrato Arven. Lei è fuggita e noi siamo riusciti a sconfiggerla.',
      ),
      {'met', 'escaped', 'defeated'},
    );
    expect(
      states('Ho incontrato Arven. Lui è fuggito e sono riuscito a ucciderla.'),
      {'met', 'escaped'},
    );
    expect(
      states(
        'I met Arven. He fled and he watched while I killed someone else.',
      ),
      {'met', 'escaped'},
    );
    expect(
      states(
        'Ho incontrato Arven. Lui è fuggito e lui ha visto che ho ucciso un altro.',
      ),
      {'met', 'escaped'},
    );
    expect(states('Ho incontrato Arven. Lui è fuggito e l’ho ucciso.'), {
      'met',
      'escaped',
      'killed',
    });
    expect(states('Ho incontrato Arven. Lui è fuggito e io l’ho uccisa.'), {
      'met',
      'escaped',
    });
    expect(states('Ho incontrato Arven. Lei è fuggita e io l’ho uccisa.'), {
      'met',
      'escaped',
      'killed',
    });
    expect(
      states('Ho incontrato Arven. Lui è fuggito e noi lo abbiamo sconfitto.'),
      {'met', 'escaped', 'defeated'},
    );
    expect(states('I met Arven. She fled and I killed her friend.'), {
      'met',
      'escaped',
    });
    expect(states('I met Arven. I killed the man he feared.'), {'met'});
    final item = DiaryMemoryBuilder(english: true).build([
      const DiaryDocument(
        id: 'item',
        author: 'Senka',
        diary: 'Journal',
        title: 'Ruby',
        text: 'I found [[oggetto:Ruby]]. He died.',
        day: 1,
      ),
    ], const []);
    expect(item.relations.where((r) => r.state == 'died'), isEmpty);
    expect(states('Ho incontrato Arven. Lui non era morto.'), {
      'met',
      'mentioned',
    });
    expect(states('Ho incontrato Arven. Il re è stato ucciso da lui.'), {
      'met',
      'mentioned',
    });
  });
  test(
    'One indexed and one named reference credit one sheet, never two namesakes',
    () {
      for (final secondSheet in [false, true]) {
        final m = DiaryMemoryBuilder().build([
          const DiaryDocument(
            id: 'd',
            author: 'P',
            diary: 'Diario',
            title: 'Pagina',
            text: 'Ho incontrato [[png:Lysa]].',
            day: 1,
          ),
        ], const []);
        final victim = m.entities.values.firstWhere((e) => e.name == 'Lysa');
        final ledger = DiaryRoleLedger()
          ..change(
            victim,
            'dead',
            DateTime(2026, 12, 12),
            note: 'Arven ha ucciso Lysa.',
          );
        ledger.apply(
          m,
          catalogue: [
            const DiaryEntity('character:0', 'Arven', 'character'),
            const DiaryEntity('character:arven', 'Arven', 'character'),
            if (secondSheet)
              const DiaryEntity('character:1', 'Arven', 'character'),
          ],
        );
        final credit = m.relations
            .where((r) => r.state == 'killed')
            .map((r) => r.from);
        expect(credit, secondSheet ? <String>[] : ['character:arven']);
      }
    },
  );
  test('An ambiguous name cannot credit two namesakes for the same kill', () {
    final m = DiaryMemory({}, [])..addCombatEscapes([first, second]);
    final ledger = DiaryRoleLedger();
    ledger.change(
      m.entities['character:senka']!,
      'dead',
      DateTime(2026, 12, 12),
      note: 'Uccisa da Volpe.',
    );
    ledger.apply(m);
    expect(m.relations.where((r) => r.state == 'killed'), isEmpty);
    expect(
      m.relations.any((r) => r.evidence.quote == 'Uccisa da Volpe.'),
      isTrue,
    );
  });
  test(
    'A written account in either language never creates a confirmed death',
    () {
      for (final text in [
        'I killed Arven.',
        'Ho ucciso Arven.',
        'Maybe Arven was killed.',
        'I did not kill Arven.',
        'Arven fled.',
      ]) {
        final m = DiaryMemoryBuilder(english: true).build(
          [
            DiaryDocument(
              id: 'd',
              author: 'Senka',
              diary: 'Journal',
              title: 'A',
              text: text,
              day: 2,
            ),
          ],
          [const DiaryEntity('a', 'Arven', 'npc')],
        );
        expect(m.entities['a']!.kind, 'npc');
        expect(
          m.relations.any((r) => r.evidence.document.isFightReceipt),
          isFalse,
        );
        if (text.startsWith('Maybe') || text.contains('not')) {
          expect(m.relations.any((r) => r.state == 'killed'), isFalse);
        }
        if (text.endsWith('fled.')) {
          expect(m.relations.any((r) => r.state == 'escaped'), isTrue);
        }
      }
    },
  );
  testWidgets(
    'Branches expose all sources, keep escaped eyes red and open the original page',
    (tester) async {
      const label = String.fromEnvironment('OculumBenchmarkLabel');
      if (label.isNotEmpty) {
        final font = FontLoader('Poppins')
          ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'));
        await font.load();
        final icons = File(
          'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
        );
        if (icons.existsSync()) {
          await (FontLoader('MaterialIcons')..addFont(
                Future.value(ByteData.sublistView(icons.readAsBytesSync())),
              ))
              .load();
        }
      }
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      for (final width in [360, 768, 1280]) {
        final english = width == 768;
        tester.view.physicalSize = Size(
          width.toDouble(),
          width == 360 ? 800 : 960,
        );
        final capture = GlobalKey();
        final ledger = DiaryRoleLedger();
        final memory = sample(english);
        addCycles(memory, english);
        memory.addStoryReceipts(
          owner: 'Senka',
          ownerTag: 'id',
          english: english,
          campaign: 'c',
          questCampaign: 'c',
          sheet: const {
            'receivedPartyQuestRewards': ['c:quest:1:0'],
            'resurrectionStoneWindow': {
              'campaignId': 'c',
              'deathId': 'd',
              'startedAtSeconds': 1,
              'expiresAtSeconds': 10801,
              'closed': true,
              'stoneUseId': 'stone:d',
            },
          },
          questRewards: const {
            'quest:1:0': {
              'id': 'quest:1:0',
              'title': 'Le guglie',
              'recipient': 'id',
            },
          },
        );
        final prior = DiaryMemory({}, [])..addCombatEscapes([first, second]);
        for (final tag in ['combat-dead:npc-a', 'combat-dead:npc-b']) {
          ledger.changeEye(prior.entities[tag]!, 'party');
          ledger.change(prior.entities[tag]!, 'npc', DateTime(2026, 12, 12));
        }
        ledger.apply(memory);
        expect(memory.entities['combat-dead:npc-b']!.kind, 'npc');
        await tester.pumpWidget(
          RepaintBoundary(
            key: capture,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ThemeData.dark().copyWith(
                textTheme: ThemeData.dark().textTheme.apply(
                  fontFamily: 'Poppins',
                ),
              ),
              home: OculumEyeMemoryPage(
                memory: memory,
                eyeRole: ledger.eyeOf,
                personalEye: ledger.personalEyeOf,
                author: 'Senka',
                ownerTotalPower: 120,
                english: english,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.enterText(find.byType(TextField).first, 'Volpe');
        await tester.pumpAndSettle();
        final roles = tester
            .widgetList<OculumMemoryEye>(find.byType(OculumMemoryEye))
            .map((eye) => eye.role);
        expect(roles, containsAll(['fled', 'dead']));
        expect(ledger.eyeOf(memory.entities['combat-dead:npc-a']!), 'party');
        await tester.tap(find.widgetWithText(ActionChip, 'Volpe').first);
        await tester.pumpAndSettle();
        final personal = find.byKey(const ValueKey('memory-personal-eye'));
        expect(personal, findsOneWidget);
        expect(
          tester
              .widget<OculumMemoryEye>(
                find.descendant(
                  of: personal,
                  matching: find.byType(OculumMemoryEye),
                ),
              )
              .role,
          'party',
        );
        await tester.tap(find.byKey(const ValueKey('eye-story-all')));
        await tester.pumpAndSettle();
        expect(
          find.textContaining(english ? '8 entries' : '8 passaggi'),
          findsOneWidget,
        );
        expect(
          tester
              .widgetList<OculumMemoryEye>(find.byType(OculumMemoryEye))
              .any((e) => e.role == 'fled'),
          isTrue,
        );
        expect(tester.takeException(), isNull);
        final firstFox = find.widgetWithText(ActionChip, 'Volpe').first;
        expect(
          tester
              .widget<OculumMemoryEye>(
                find.descendant(
                  of: firstFox,
                  matching: find.byType(OculumMemoryEye),
                ),
              )
              .role,
          'fled',
        );
        if (label.isNotEmpty) {
          await tester.runAsync(() async {
            final image =
                await (capture.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary)
                    .toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            final dir = Directory(
              'output/ui/${label.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}',
            )..createSync(recursive: true);
            File(
              '${dir.path}/branches-$width.png',
            ).writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
        await tester.tap(firstFox);
        await tester.pumpAndSettle();
        expect(
          find.textContaining(english ? '2 entries' : '2 passaggi'),
          findsOneWidget,
        );
        await tester.tap(find.byType(InputChip).first);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ChoiceChip, 'Quest'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Le guglie'), findsOneWidget);
        expect(
          find.textContaining(english ? '1 entry ·' : '1 passaggio ·'),
          findsOneWidget,
        );
        expect(
          find.textContaining(english ? 'Unknown date' : 'Data sconosciuta'),
          findsOneWidget,
        );
        await tester.tap(
          find.widgetWithText(
            ChoiceChip,
            english ? 'Resurrection' : 'Resurrezione',
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining(english ? 'back to life' : 'riportato in vita'),
          findsOneWidget,
        );
        expect(find.textContaining('Le guglie'), findsNothing);
        await tester.tap(find.widgetWithText(ChoiceChip, 'Rebirth'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining(english ? '2 entries' : '2 passaggi'),
          findsOneWidget,
        );
        expect(
          find.textContaining(english ? 'level 19' : 'livello 19'),
          findsWidgets,
        );
        await tester.tap(find.widgetWithText(ChoiceChip, 'Fight'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining(english ? '3 entries' : '3 passaggi'),
          findsOneWidget,
        );
        await tester.tap(
          find.widgetWithText(
            ChoiceChip,
            english ? 'Journals & notes' : 'Diari e note',
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Il patto'), findsOneWidget);
        await tester.tap(
          find.text(english ? 'Written source' : 'Fonte scritta'),
        );
        await tester.pumpAndSettle();
        expect(find.byType(SelectableText), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    },
  );
}
