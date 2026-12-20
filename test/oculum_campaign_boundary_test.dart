import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_campaign_references.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

Future<(dynamic, OculumPerformanceProbe)> _campaign(WidgetTester tester) async {
  final (state, p) = await mountFight(tester);
  state.campagneOculum.clear();
  state.activeCampaignId = 'a';
  state.campaignNameController.text = 'Prima';
  state.masterSessionController.text = 'Segreto sintetico di A';
  state.sheetSidebarFolders.add({'id': 'luna', 'name': 'Luna'});
  state.sheetSidebarPlacements[p.ownerTag()] = <String, dynamic>{
    'folder': 'luna',
  };
  state.pawnDamageReceipts['test-A'] = <String, dynamic>{'value': 1};
  state.pawnPendingDamage = <String, dynamic>{'id': 'pending-A'};
  state.masterInitiativePublished = true;
  state.masterInitiativeRound = 4;
  state.masterInitiativeGroups[0]['name'] = 'Arena A';
  state.newCampaignNameController.text = 'Seconda';
  p.setWorldClock({'seconds': 19208, 'revision': 4});
  return (state, p);
}

void _fresh(OculumPerformanceProbe p) {
  final data = p.campaignSnapshot();
  final groups = (data['masterInitiativeGroups'] as List).cast<Map>();
  expect(data['masterInitiativeTokens'], isEmpty);
  expect(groups, isNotEmpty);
  for (final g in groups) {
    expect(g['tokens'], isEmpty);
    expect(g['fightStarted'], isFalse);
    expect(g['published'], isFalse);
    expect(g['round'], 0);
  }
  expect(data['masterInitiativeRound'], 0);
  expect(data['masterInitiativePublished'], isFalse);
  expect(data['masterSessionNotes'], isEmpty);
  expect(data['sheetSidebarPlacements'], isEmpty);
  expect(data['sheetSidebarFolders'], isEmpty);
  expect(data['pawnDamageReceipts'], isEmpty);
  expect(data['pawnPendingDamage'], isEmpty);
  expect(data['storySessionNotes'], isEmpty);
  expect(data['localMapTokens'], isEmpty);
  expect(data['schedePersonaggio'], hasLength(1));
  expect(p.worldSeconds(), 0);
}

Future<void> _completeArchive(
  WidgetTester tester,
  Future<void> operation,
) async {
  var complete = false;
  final result = operation.whenComplete(() => complete = true);
  final elapsed = Stopwatch()..start();
  while (!complete && elapsed.elapsed < const Duration(seconds: 15)) {
    await tester.pump(const Duration(milliseconds: 25));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
  }
  expect(complete, isTrue, reason: 'Archiving must complete');
  await result;
}

void main() {
  testWidgets(
    'Archivia e riparti keeps one original ID, one blank and all campaign data',
    (tester) async {
      final (s, p) = await _campaign(tester);
      final a = p.campaignSnapshot();
      a['futureLocalSetting'] = {
        'rows': [0, false],
      };
      s.campagneOculum.add(a);
      s.monsterBookPartyDiscoveries['a:beast'] = <String, dynamic>{
        'seen': true,
      };
      s.partyChestCampaigns['a'] = <String, dynamic>{'coins': 31};
      await _completeArchive(
        tester,
        Future.wait([p.archiveCampaign(), p.archiveCampaign()]),
      );
      expect(s.campagneOculum, hasLength(2));
      _fresh(p);
      expect(p.campaignSnapshot().containsKey('futureLocalSetting'), isFalse);
      final previous = (s.campagneOculum as List).singleWhere(
        (dynamic c) => c['id'] == 'a',
      );
      final stamp = previous['archivedAt'];
      expect(stamp, isA<String>());
      expect(previous['masterSessionNotes'], 'Segreto sintetico di A');
      expect(previous['monsterBookPartyDiscoveries'].keys.toList(), [
        'a:beast',
      ]);
      expect(previous['partyChestCampaigns']['a']['coins'], 31);
      expect(previous['name'], startsWith('Archivio'));
      expect(previous['futureLocalSetting']['rows'], [0, false]);
      await tester.runAsync(() => p.switchCampaign('a'));
      expect(p.campaignSnapshot()['archivedAt'], stamp);
      expect(p.campaignSnapshot()['futureLocalSetting']['rows'], [0, false]);
      expect(p.worldSeconds(), 19208);
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Archive cannot bypass an unreadable save or clear its protection',
    (tester) async {
      final (s, p) = await _campaign(tester);
      s.campagneOculum.add(p.campaignSnapshot());
      s.salvataggioBloccatoPerErrore = true;
      s.ultimoErroreCaricamentoSalvataggio = 'primary not readable';
      await _completeArchive(tester, p.archiveCampaign());
      expect(s.salvataggioBloccatoPerErrore, isTrue);
      expect(s.ultimoErroreCaricamentoSalvataggio, 'primary not readable');
      expect(s.activeCampaignId, 'a');
      expect(s.campagneOculum, hasLength(1));
      s.salvataggioBloccatoPerErrore = false;
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'A legacy campaign ID with a colon does not share bestiary unlocks',
    (tester) async {
      final (s, p) = await _campaign(tester);
      final nested = p.campaignSnapshot()..['id'] = 'a:b';
      s.campagneOculum.addAll([p.campaignSnapshot(), nested]);
      s.monsterBookPartyDiscoveries['a:b:beast'] = <String, dynamic>{
        'seen': true,
      };
      s.monsterBookPartyDiscoveries['a:owl'] = <String, dynamic>{'seen': true};
      expect(
        p.campaignSnapshot()['monsterBookPartyDiscoveries'].keys.toList(),
        ['a:owl'],
      );
      await tester.runAsync(() => p.switchCampaign('a:b'));
      expect(
        p.campaignSnapshot()['monsterBookPartyDiscoveries'].keys.toList(),
        ['a:b:beast'],
      );
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Nuova campagna isolata, A e B conservano turni, note, orologi e ricevute',
    (tester) async {
      final (state, p) = await _campaign(tester);
      final tag = p.ownerTag();
      await tester.runAsync(
        () async => Future.wait([p.createCampaign(), p.createCampaign()]),
      );
      final b = state.activeCampaignId as String;
      expect(b, isNot('a'));
      expect(p.ownerTag(), isNot(tag));
      expect(state.campagneOculum, hasLength(2));
      expect(state.modalitaMaster, isTrue);
      _fresh(p);
      state.masterSessionController.text = 'Solo B';
      state.pawnDamageReceipts['test-B'] = <String, dynamic>{'value': 2};
      p.setWorldClock({'seconds': 421});
      await tester.runAsync(() => p.switchCampaign('a'));
      final a = p.campaignSnapshot();
      expect(p.ownerTag(), tag);
      expect(a['name'], 'Prima');
      expect(a['masterInitiativeTokens'], hasLength(3));
      expect(a['masterInitiativeGroups'][0]['fightStarted'], isTrue);
      expect(a['masterInitiativeGroups'][0]['name'], 'Arena A');
      expect(a['masterInitiativePublished'], isTrue);
      expect(a['masterInitiativeRound'], 4);
      expect(a['masterSessionNotes'], 'Segreto sintetico di A');
      expect(a['sheetSidebarPlacements'][tag]['folder'], 'luna');
      expect(a['sheetSidebarFolders'], hasLength(1));
      expect(a['pawnDamageReceipts'].keys.toList(), ['test-A']);
      expect(a['pawnPendingDamage']['id'], 'pending-A');
      expect(p.worldSeconds(), 19208);
      await tester.runAsync(() => p.switchCampaign(b));
      final b2 = p.campaignSnapshot();
      expect(b2['masterSessionNotes'], 'Solo B');
      expect(b2['pawnDamageReceipts'].keys.toList(), ['test-B']);
      expect(b2['masterInitiativeTokens'], isEmpty);
      expect(p.worldSeconds(), 421);
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Resta qui conserva la stanza. Esci annulla anche la riconnessione',
    (tester) async {
      final (s, p) = await _campaign(tester);
      s.realtimeAutoReconnectEnabled = true;
      final cancelled = p.createCampaign();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Resta qui'));
      await tester.pumpAndSettle();
      await cancelled;
      expect(s.activeCampaignId, 'a');
      expect(s.masterInitiativeTokens, hasLength(3));
      expect(s.realtimeAutoReconnectEnabled, isTrue);
      final accepted = p.createCampaign();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('campaign-leave-room')));
      await tester.pump(const Duration(milliseconds: 400));
      await accepted;
      expect(s.activeCampaignId, isNot('a'));
      expect(s.realtimeAutoReconnectEnabled, isFalse);
      _fresh(p);
      await closeFixture(tester, p);
    },
  );

  testWidgets('Eliminando l’ultima campagna non riappare il suo Fight', (
    tester,
  ) async {
    final (s, p) = await _campaign(tester);
    final action = p.deleteCampaignPermanently();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elimina per sempre'));
    await tester.pump(const Duration(milliseconds: 400));
    await action;
    expect(s.campagneOculum, hasLength(1));
    expect(s.activeCampaignId, isNot('a'));
    _fresh(p);
    await closeFixture(tester, p);
  });

  test(
    'Il controllo conta i tag unici, rispetta ospiti, prove, omonimi e non riscrive dati',
    () {
      final records = [
        {
          'id': 'a',
          'schedePersonaggio': [
            {'sheetTag': 'esca'},
          ],
        },
        {
          'id': 'b',
          'schedePersonaggio': [
            {'sheetTag': 'ESTERNO', 'nome': 'Eco'},
          ],
        },
        {
          'id': 'c',
          'campaignDirectoryOwnerId': 'diverso',
          'schedePersonaggio': [
            {'id': 'OSPITE'},
          ],
        },
      ];
      final turns = [
        {
          'id': 'primo',
          'tokens': [
            {'sheetTag': 'vecchio'},
          ],
        },
        {
          'id': 'secondo',
          'tokens': [
            {'sheetTag': 'ESTERNO'},
            {'sheetTag': 'OSPITE'},
            {'sheetTag': 'esca'},
          ],
        },
        {
          'id': 'prova',
          'trainingMode': true,
          'tokens': [
            {'sheetTag': 'x'},
          ],
        },
        {
          'id': 'bozza',
          'masterOnlyDraft': true,
          'tokens': [
            {'sheetTag': 'y'},
          ],
        },
      ];
      final placed = {
        'locale': {'folder': 'ok'},
        'ospite': {'folder': 'ok'},
        'origine': {'folder': 'manca'},
      };
      final folders = [
        {'id': 'ok'},
        {'id': '1', 'parent': '2'},
        {'id': '2', 'parent': '1'},
        {'id': '3', 'parent': 'manca'},
      ];
      final live = [
        {'sheetTag': 'lo cale'},
        {'sheetTag': 'origine'},
        {'sheetTag': ' ES TERNO '},
        {'sheetTag': 'Esterno'},
        {'sheetTag': 'Ospite'},
        {'id': 'oggetto'},
        for (final key in [
          'temporaryTurn',
          'duplicateAction',
          'encounterObject',
          'isSummon',
          'forgottenByBalena',
        ])
          {'sheetTag': 'scarta-$key', key: true},
      ];
      final originals = [records, turns, placed, folders, live];
      final before = jsonEncode(originals);
      final result = OculumCampaignReferences.check(
        activeId: 'a',
        campaigns: records,
        currentSheets: [
          {
            'nome': 'Eco',
            'sheetTag': 'locale',
            'realtimeSourceSheetTag': 'origine',
          },
        ],
        turnGroups: turns,
        selectedId: 'primo',
        liveTokens: live,
        folders: folders,
        placements: placed,
      );
      expect(result.otherCampaign, 1);
      expect(result.notHere, 2);
      expect(result.placements, 2);
      expect(result.folders, 3);
      expect(result.groups, [
        (number: 1, other: 1, unknown: 1),
        (number: 2, other: 1, unknown: 2),
      ]);
      expect(jsonEncode(originals), before);
    },
  );

  testWidgets(
    'Controlla su telefono lascia inalterata la pedina ospite e sparisce nella nuova campagna',
    (tester) async {
      final (s, p) = await _campaign(tester);
      final before = jsonEncode(p.campaignSnapshot()['masterInitiativeTokens']);
      final host = Overlay.of(s.context as BuildContext, rootOverlay: true);
      final entry = OverlayEntry(
        builder: (_) => Positioned(
          top: 40,
          left: 0,
          width: 320,
          child: Material(
            child: MediaQuery(
              data: const MediaQueryData(
                textScaler: TextScaler.linear(1.35),
                size: Size(320, 680),
              ),
              child: p.campaignWarning(),
            ),
          ),
        ),
      );
      host.insert(entry);
      await tester.pump();
      expect(find.text('Riferimenti da verificare'), findsOneWidget);
      expect(find.text('Pedine senza scheda locale · 2'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('campaign-reference-details')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Gruppo 1 ·'), findsOneWidget);
      expect(find.text('Segreto sintetico di A'), findsNothing);
      await tester.tap(find.text('Chiudi').last);
      await tester.pumpAndSettle();
      expect(
        jsonEncode(p.campaignSnapshot()['masterInitiativeTokens']),
        before,
      );
      await tester.runAsync(p.createCampaign);
      entry.markNeedsBuild();
      await tester.pump();
      expect(
        find.byKey(const ValueKey('campaign-reference-review')),
        findsNothing,
      );
      entry.remove();
      entry.dispose();
      await closeFixture(tester, p);
    },
  );
}
