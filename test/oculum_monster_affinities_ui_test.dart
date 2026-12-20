import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/pages/oculum_dungeon/monster_book.dart';
import 'package:oculum/services/oculum_realtime_service.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

const _species = 'golem_runico';
const _point = 'Giunto azzurro di prova';
const _summary = ValueKey('species-affinities');
const _fold = ValueKey('species-affinities-$_species');

class _Guest extends OculumRealtimeService {
  _Guest()
    : super(
        roomId: 'room',
        playerName: 'Guest',
        onEvent: (_, _) {},
        onStatusChanged: (_) {},
        onPresenceChanged: (_) {},
      ) {
    authenticatedRole = 'player';
  }
  @override
  bool get isConnected => true;
}

Future<(dynamic, OculumPerformanceProbe)> _setup(WidgetTester tester) async {
  final (state, probe) = await mountFight(tester);
  state.activeCampaignId = 'test-bestiary';
  state.datiCaricati = false;
  final source = monsterBookEntryById(_species)!;
  configureMonsterBookEntries(
    customEntries: [
      source.copyWith(
        weakPointIt: _point,
        damageResistancePresets: const {
          '': 'Immunità',
          'gelo': 'Alta Resistenza',
          'ghiaccio': 'Debolezza',
          'fuoco': 'Fragilità Semi Letale',
          'taglio': 'Normale',
          'acido': 'immunita',
          'luce': 'Rigenerazione',
          'pietra': 'Alta Resistenza',
        },
      ),
    ],
  );
  addTearDown(resetMonsterBookEntries);
  return (state, probe);
}

Future<void> _pump(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 450));
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await tester.tap(f.first);
  await _pump(tester);
}

void _checkSummary(WidgetTester tester) {
  expect(find.byKey(_summary), findsOneWidget);
  Finder badge(String id) => find.byKey(ValueKey('species-affinity-$id'));
  expect(badge('taglio'), findsNothing);
  expect(badge('ghiaccio'), findsNothing);
  expect(badge('sconosciuto'), findsNothing);
  for (final (id, value) in [
    ('gelo', '−50%'),
    ('fuoco', '+250%'),
    ('acido', '−100%'),
    ('sacro', 'cura 25%'),
    ('pietra', 'Pietra  −50%'),
  ]) {
    expect(badge(id), findsOneWidget);
    final text = tester.widget<Text>(
      find.descendant(of: badge(id), matching: find.byType(Text)),
    );
    expect(text.textSpan!.toPlainText(), contains(value));
    expect(tester.widget<Semantics>(badge(id)).properties.label, isNotEmpty);
  }
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets(
    'Party reads species after identification, independently of weak point. Changing campaign revokes the dialog.',
    (tester) async {
      final (state, p) = await _setup(tester);
      state.modalitaMaster = false;
      state.sonoCoMaster = false;
      tester.view.physicalSize = const Size(390, 844);
      p.rememberMonsterDiscovery(_species, seen: true);
      final page = p.showMonsterBookEntry(_species);
      await _pump(tester);
      expect(find.text('???'), findsOneWidget);
      expect(find.byKey(_summary), findsNothing);
      expect(find.textContaining(_point), findsNothing);
      expect(find.textContaining('Uccisioni registrate'), findsOneWidget);
      p.rememberMonsterDiscovery(_species, nameKnown: true);
      await _pump(tester);
      _checkSummary(tester);
      expect(find.textContaining('Uccisioni registrate'), findsOneWidget);
      expect(find.textContaining(_point), findsNothing);
      expect(find.textContaining('Potenza base · Livello 0'), findsNothing);
      p.rememberMonsterPage(_species);
      await _pump(tester);
      _checkSummary(tester);
      expect(find.textContaining(_point), findsWidgets);
      expect(find.textContaining('Potenza base · Livello 0'), findsOneWidget);
      state.updateOculumHomeUi(() {
        state.activeCampaignId = 'other';
      });
      await _pump(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byKey(_summary), findsNothing);
      await page;
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Remembered anatomical point and theme do not disclose the species or affinities alone',
    (tester) async {
      final (state, p) = await _setup(tester);
      state.modalitaMaster = false;
      state.sonoCoMaster = false;
      p.rememberMonsterDiscovery(_species, seen: true, weakPoint: true);
      p.unlockCreatureTheme(_species, theme: true);
      final page = p.showMonsterBookEntry(_species);
      await _pump(tester);
      expect(find.text('???'), findsOneWidget);
      expect(find.textContaining(_point), findsNothing);
      expect(find.byKey(_summary), findsNothing);
      p.rememberMonsterPage(_species);
      await _pump(tester);
      expect(find.byKey(_summary), findsOneWidget);
      state.updateOculumHomeUi(() {
        state.partyChestCampaigns[p.permissionCampaignId] = <String, dynamic>{
          'forgottenMonsterIds': [oculumPartyHuntSpeciesId(_species)],
        };
      });
      await _pump(tester);
      expect(find.byType(AlertDialog), findsNothing);
      await page;
      final forgotten = p.showMonsterBookEntry(_species);
      await _pump(tester);
      expect(find.text('???'), findsOneWidget);
      expect(find.textContaining(_point), findsNothing);
      expect(find.byKey(_summary), findsNothing);
      expect(find.textContaining('Potenza base · Livello 0'), findsNothing);
      await _tap(tester, find.widgetWithText(TextButton, 'Chiudi'));
      await forgotten;
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Master dossier loses its title and private information when its role is revoked',
    (tester) async {
      final (state, p) = await _setup(tester);
      final monster = monsterBookEntryById(_species)!;
      state.monsterBookFinishedOnly = false;
      state.monsterBookSearchController.text = monster.nameIt;
      final panel = p.masterMonsterBook();
      final overlay = Overlay.of(tester.element(find.byType(OculumHomePage)));
      final holder = OverlayEntry(
        builder: (_) => Positioned.fill(
          child: Material(child: SingleChildScrollView(child: panel)),
        ),
      );
      overlay.insert(holder);
      await _pump(tester);
      final row = find.widgetWithText(ListTile, monster.nameIt);
      await _tap(tester, row);
      holder.remove();
      holder.dispose();
      await tester.pump();
      expect(
        find.text('${monster.nameIt} · abilità ed effetti'),
        findsOneWidget,
      );
      _checkSummary(tester);
      state.updateOculumHomeUi(() {
        state.modalitaMaster = false;
        state.sonoCoMaster = false;
        state.isMasterHost = false;
      });
      await _pump(tester);
      expect(find.text('${monster.nameIt} · abilità ed effetti'), findsNothing);
      expect(find.byKey(_summary), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Private creator suggestions show base affinities without spawning or purchasing',
    (tester) async {
      final (state, p) = await _setup(tester);
      state.schedePersonaggio[0]['selectedPlaneId'] = 'affogato';
      final count = state.schedePersonaggio.length;
      var closed = false;
      final creation = p.showFightCreator().then((_) => closed = true);
      await _pump(tester);
      await _tap(
        tester,
        find.widgetWithText(ChoiceChip, 'Suggerimenti per area'),
      );
      final tile = tester
          .widgetList<ListTile>(find.byType(ListTile))
          .firstWhere((w) => '${w.key}'.contains('fight-creator-suggestion-'));
      await _tap(tester, find.byKey(tile.key!));
      expect(find.byKey(_summary), findsOneWidget);
      expect(state.schedePersonaggio.length, count);
      expect(p.creatureKnowledge(_species), isNull);
      state.updateOculumHomeUi(() {
        state.activeCampaignId = 'other';
      });
      // The creator checks permissions independently of the species dialog.
      // Pump the exit animation as well as the revocation.
      for (int i = 0; i < 4 && !closed; i++) {
        await _pump(tester);
      }
      expect(closed, isTrue);
      expect(find.byKey(_summary), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      await creation;
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'A personal alias never unlocks the remote creature. Public knowledge updates the live commands.',
    (tester) async {
      final (state, p) = await _setup(tester);
      final id = state.selectedMasterInitiativeGroupId as String;
      final tokens = state.masterInitiativeTokens as List<Map<String, dynamic>>;
      for (final t in tokens) {
        t['fightInstanceId'] = 'active';
      }
      final target = tokens[1];
      target['monsterBookId'] = _species;
      target['name'] = '???';
      state.encounterPlayerIdentities['ENEMY'] = <String, dynamic>{
        'name': 'Soprannome',
      };
      final shared = <String, dynamic>{
        ...state.masterInitiativeGroups.first as Map<String, dynamic>,
        'encounterId': id,
        'campaignId': 'test-bestiary',
        'fightStarted': true,
        'fightInstanceId': 'active',
        'tokens': tokens,
      };
      state.modalitaMaster = false;
      state.realtimeService = _Guest();
      state.realtimeVisibleInitiativeSnapshot = shared;
      state.realtimeSelectedEncounterId = id;
      state.updateOculumHomeUi(() {
        state.paginaCorrente = 0;
        state.activeGameMod = '';
        state.temiOldSchool = false;
        state.nuovoDesignOculum = 'cattedrale';
        state.referenceSheetSection = 'general';
        state.datiCaricati = true;
      });
      await tester.pump();
      await _tap(tester, find.byKey(ValueKey('eiva_open_$id')));
      tester.view.physicalSize = const Size(390, 844);
      await tester.pump();
      await _tap(tester, find.byKey(const ValueKey('eiva_participants')));
      await _tap(tester, find.byKey(const ValueKey('eiva_participant_ENEMY')));
      expect(find.text('Soprannome'), findsWidgets);
      p.rememberMonsterPage(_species);
      await _pump(tester);
      expect(find.byKey(_fold), findsNothing);
      state.updateOculumHomeUi(() {
        target['name'] = 'Golem';
      });
      await _pump(tester);
      expect(find.byKey(_fold), findsOneWidget);
      await _tap(tester, find.byKey(_fold));
      _checkSummary(tester);
      expect(find.textContaining(_point), findsNothing);
      state.updateOculumHomeUi(() {
        target['forgottenByBalena'] = true;
      });
      await _pump(tester);
      expect(find.byKey(_fold), findsNothing);
      expect(find.byKey(_summary), findsNothing);
      state.updateOculumHomeUi(() {
        target.remove('forgottenByBalena');
        target['hidden'] = true;
      });
      await _pump(tester);
      expect(find.byKey(_fold), findsNothing);
      state.realtimeService = null;
      await closeFixture(tester, p);
    },
  );
}
