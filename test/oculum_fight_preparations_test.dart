import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pointycastle/digests/sha256.dart';
import 'package:oculum/fight/settings.dart' show FightSettings;
import 'package:oculum/fight/stage.dart' show EivaStage, Fighter;
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_realtime_service.dart';
import 'oculum_theme_effects_portrait_test.dart' show mountSheet;
import 'oculum_october27_resources_test.dart' show closeFixture;

void _stubArtwork(WidgetTester tester) {
  // This fixture only checks interaction. The artwork lives in the asset bundle.
  final png = img.encodePng(img.Image(width: 2, height: 2));
  tester.binding.defaultBinaryMessenger.setMockMessageHandler(
    'flutter/assets',
    (message) async {
      final key = utf8.decode(
        message!.buffer.asUint8List(
          message.offsetInBytes,
          message.lengthInBytes,
        ),
      );
      if (key == "AssetManifest.bin") {
        return const StandardMessageCodec().encodeMessage(<String, dynamic>{});
      }
      if (key.endsWith('.png')) return ByteData.sublistView(png);
      return null;
    },
  );
}

Future<void> _waitFor(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 70 && !ready(); i++) {
    await tester.runAsync(
      () async => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 25));
  }
}

/// A connected authoritative Master transport with an in-memory outbox.
/// Production sender paths run; no live room, HTTP or database is used.
class _ConnectedMaster extends OculumRealtimeService {
  _ConnectedMaster()
    : super(
        roomId: 'private-creator-fixture',
        playerName: 'Master',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = 'master';
  }
  @override
  bool get isConnected => true;
  final snapshots = <Map<String, dynamic>>[];
  final sheets = <Map<String, dynamic>>[];
  @override
  Future<void> sendInitiativeSnapshot({
    required Map<String, dynamic> snapshot,
    required String campaignId,
    required String campaignName,
    required bool closed,
  }) async {
    snapshots.add(jsonDecode(jsonEncode(snapshot)) as Map<String, dynamic>);
  }

  @override
  Future<bool> sendSharedSheetConfirmed({
    required Map<String, dynamic> sheet,
    required String campaignId,
    required String campaignName,
    required String sheetId,
    required String sheetName,
    required String ownerTag,
    required String senderRole,
    required String targetAudience,
    required bool fromMaster,
    required bool masterParty,
    List<String> targetTags = const [],
    List<String> allowClearFields = const [],
    String deliveryId = '',
  }) async {
    sheets.add({
      'id': sheetId,
      'audience': targetAudience,
      'sheet': jsonDecode(jsonEncode(sheet)),
    });
    return true;
  }
}

Finder _key(String id) => find.byKey(ValueKey('fight-$id'));
Future<void> _tap(WidgetTester tester, Finder target) async {
  await Scrollable.ensureVisible(tester.element(target), alignment: .5);
  await tester.pump();
  expect(target.hitTestable(), findsOneWidget);
  await tester.tap(target);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

Future<void> _saved(WidgetTester tester, String label) async {
  await _waitFor(tester, () => _key('plan-notice').evaluate().isNotEmpty);
  expect(tester.widget<Text>(_key('plan-notice')).data, 'Salvata · $label');
}

Future<void> _choose(WidgetTester tester, String label) async {
  await _tap(tester, _key('plan-open'));
  await _waitFor(
    tester,
    () => find.text('Preparazioni private').evaluate().isNotEmpty,
  );
  await tester.pump(const Duration(milliseconds: 400));
  await _tap(tester, find.text(label).last);
  await _waitFor(tester, () => _key('plan-notice').evaluate().isNotEmpty);
  expect(tester.widget<Text>(_key('plan-notice')).data, 'Aperta · $label');
}

File _archive(Directory dir) => dir.listSync().whereType<File>().singleWhere(
  (f) =>
      f.path.endsWith('.json') &&
      f.uri.pathSegments.last.startsWith(
        base64Url.encode(utf8.encode('oculum_plans')).replaceAll('=', ''),
      ),
);

const wolf = 'WolfOcu:3690AA01';

Future<(dynamic, OculumPerformanceProbe, _ConnectedMaster)> _master(
  WidgetTester tester, {
  bool active = true,
}) async {
  _stubArtwork(tester);
  final state = await mountSheet(tester, const Size(1440, 1000));
  await _waitFor(tester, () => state.campagneOculum.isNotEmpty as bool);
  expect(state.campagneOculum, isNotEmpty);
  state.modalitaMaster = true;
  final p = OculumPerformanceProbe(state);
  p.ensureSheetTags();
  // mountSheet has already raised Volontà to 12. Resolve its one-time
  // reward before taking the immutable party snapshot, not on the first
  // unrelated save requested by the Fight Creator.
  expect(p.grantThreshold(stat: 'volonta', variant: 0), isTrue);

  final transport = _ConnectedMaster();
  state.realtimeService = transport;
  final owner = p.ownerTag();
  state.schedePersonaggio.first['inMasterParty'] = true;
  state.schedePersonaggio.first['nome'] = 'Private Hero';
  state.nomeController.text = 'Private Hero';

  state.schedePersonaggio.add(<String, dynamic>{
    ...p.snapshot(),
    'id': wolf,
    'sheetTag': wolf,
    'nome': 'Lupo',
    'tipoScheda': 'Mostro',
    'currentHp': '27',
    'resilienza': '10',
    'inMasterParty': false,
    'masterSideOverride': 'enemy',
  });
  p.ensureSheetTags();
  state.masterInitiativeTokens
    ..clear()
    ..add(<String, dynamic>{
      'id': owner,
      'sheetTag': owner,
      'side': 'ally',
      'name': 'Hero',
      'status': 'active',
    });
  state.masterInitiativeGroups.clear();
  p.ensureEncounters();
  p.recordCurrentEncounter();
  state.masterInitiativeGroups.first['fightStarted'] = active;
  p.cancelPendingSave();

  return (state, p, transport);
}

void main() {
  testWidgets(
    'Due preparazioni private con gli stessi PG e un Fight in corso',
    (tester) async {
      final (state, p, transport) = await _master(tester);
      final owner = p.ownerTag();
      final originalSheets = jsonEncode(state.schedePersonaggio);
      final originalGroups = jsonEncode(state.masterInitiativeGroups);
      final originalTokens = jsonEncode(state.masterInitiativeTokens);
      final selected = state.selectedMasterInitiativeGroupId;

      final creator = p.showFightCreator();
      await tester.pumpAndSettle();
      final hero = _key('creator-sheet-$owner');
      if (tester.widget<CheckboxListTile>(hero).value != true) {
        await _tap(tester, hero);
      }
      await _tap(tester, _key('creator-sheet-$wolf'));
      // A. The quick path must be just as safe as the archived path.
      expect(
        tester.widget<FilledButton>(_key('creator-prepare')).enabled,
        isFalse,
      );
      expect(find.textContaining('Occupato ·'), findsOneWidget);
      expect(tester.widget<TextButton>(_key('plan-save')).enabled, isTrue);
      await tester.enterText(_key('creator-name'), 'Ponte');
      await _tap(tester, _key('plan-save'));
      await _saved(tester, 'Ponte');
      expect(_key('plan-monster-$wolf'), findsOneWidget);
      expect(find.textContaining('Occupato ·'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(_key('creator-prepare')).enabled,
        isFalse,
      );
      await _tap(tester, _key('creator-training-mode'));
      await tester.enterText(_key('creator-name'), 'Torre');
      await _tap(tester, _key('plan-copy'));
      await _saved(tester, 'Torre');
      await _tap(tester, find.text('Chiudi').last);
      await creator;
      final file = _archive(await state.saveBlobDirectoryFuture as Directory);
      final raw = file.readAsStringSync();
      final data = jsonDecode(raw) as Map;
      expect(data['plans'], hasLength(2));
      expect(data['models'], hasLength(1));
      expect(raw, isNot(contains('Private Hero')));
      for (final plan in data['plans']) {
        expect(plan['slots'][owner], 'ally');
        expect(plan['slots'][wolf], 'enemy');
        expect(plan['training'], plan['name'] == 'Torre');
      }
      expect(jsonEncode(state.masterInitiativeGroups), originalGroups);
      expect(jsonEncode(state.masterInitiativeTokens), originalTokens);
      expect(jsonEncode(state.schedePersonaggio), originalSheets);
      expect(state.selectedMasterInitiativeGroupId, selected);
      expect(transport.snapshots, isEmpty);
      expect(transport.sheets, isEmpty);

      state.schedePersonaggio.last['currentHp'] = '1';
      final next = p.showFightCreator();
      await tester.pumpAndSettle();
      await _choose(tester, 'Ponte');
      expect(find.textContaining('27 PV'), findsOneWidget);
      await _choose(tester, 'Torre');
      expect(find.text('Prepara allenamento'), findsOneWidget);
      await _tap(tester, find.text('Chiudi').last);
      await next;
      expect(jsonEncode(state.masterInitiativeGroups), originalGroups);
      expect(jsonEncode(p.campaignSnapshot()), isNot(contains('Ponte')));
      expect(jsonEncode(p.snapshot()), isNot(contains('Torre')));
      expect(transport.snapshots, isEmpty);
      expect(transport.sheets, isEmpty);
      state.realtimeService = null;
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'Telefono, nomi squadre, copia ed entrata esplicita nella Turnistica con un nemico indipendente',
    (tester) async {
      final (state, p, transport) = await _master(tester, active: false);
      tester.view.physicalSize = const Size(390, 844);
      await tester.pump();
      state.schedePersonaggio.first['inMasterParty'] = false;
      final owner = p.ownerTag();
      final count = state.masterInitiativeGroups.length as int;
      final creator = p.showFightCreator();
      await tester.pumpAndSettle();
      await _tap(tester, _key('creator-sheet-$owner'));
      await _tap(tester, _key('creator-sheet-$wolf'));
      await _tap(tester, _key('creator-rename-enemy'));
      await tester.enterText(_key('creator-team-name'), 'Branco');
      await _tap(tester, _key('creator-team-save'));
      await tester.enterText(_key('creator-name'), 'Scala');
      await _tap(tester, _key('plan-save'));
      await _saved(tester, 'Scala');
      await _tap(tester, _key('plan-copy'));
      await _saved(tester, 'Scala (2)');
      await _tap(tester, _key('creator-rename-enemy'));
      await tester.enterText(_key('creator-team-name'), 'Banda');
      await _tap(tester, _key('creator-team-save'));
      await _tap(tester, _key('plan-save'));
      await _waitFor(tester, () => _key('plan-confirm').evaluate().isNotEmpty);
      await tester.pump(const Duration(milliseconds: 400));
      await _tap(tester, _key('plan-confirm'));
      await _saved(tester, 'Scala (2)');
      await _choose(tester, 'Scala');
      expect(find.textContaining('Branco:'), findsOneWidget);
      expect(find.textContaining('Banda:'), findsNothing);
      expect(state.masterInitiativeGroups, hasLength(count));
      final savedHero = jsonEncode(state.schedePersonaggio.first);
      state.schedePersonaggio.last['currentHp'] = '1';
      await _tap(tester, _key('creator-prepare'));
      expect(_key('creator-dialog'), findsNothing);
      await creator;
      expect(state.masterInitiativeGroups, hasLength(count + 1));
      expect(state.masterInitiativeGroups.last['name'], 'Scala');
      expect(state.masterInitiativeTokens, hasLength(2));
      expect(
        state.masterInitiativeTokens.any((token) => token['sheetTag'] == owner),
        isTrue,
      );
      expect(state.masterInitiativeGroups.last['published'], false);
      expect(state.masterInitiativeGroups.last['fightStarted'], isNot(true));
      expect(state.schedePersonaggio, hasLength(3));
      expect(jsonEncode(state.schedePersonaggio.first), savedHero);
      expect(state.schedePersonaggio[1]['currentHp'], '1');
      expect(state.schedePersonaggio.last['currentHp'], '27');
      expect(state.schedePersonaggio.last['sheetTag'], isNot(wolf));
      expect(state.schedePersonaggio.last['masterOnlyDraft'], isTrue);
      expect(transport.snapshots, isEmpty);
      expect(transport.sheets, isEmpty);
      state.realtimeService = null;
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Nessuna sostituzione per tag mancante, nessun accesso da altra campagna o da Co-Master',
    (tester) async {
      final (state, p, transport) = await _master(tester, active: false);
      const stranger = 'MageOcu:1690AD02';
      state.schedePersonaggio.add(<String, dynamic>{
        ...p.snapshot(),
        'id': stranger,
        'sheetTag': stranger,
        'nome': 'Ari',
        'realtimeSharedSheet': true,
        'inMasterParty': false,
        'masterSideOverride': 'enemy',
      });
      p.ensureSheetTags();
      final creator = p.showFightCreator();
      await tester.pumpAndSettle();
      await _tap(tester, _key('creator-sheet-$stranger'));
      await tester.enterText(_key('creator-name'), 'Bosco');
      await _tap(tester, _key('plan-save'));
      await _saved(tester, 'Bosco');
      final file = _archive(await state.saveBlobDirectoryFuture as Directory);
      final raw = file.readAsStringSync();
      expect((jsonDecode(raw) as Map)['models'], isEmpty);
      await _tap(tester, find.text('Chiudi').last);
      await creator;

      state.schedePersonaggio.removeLast();
      final campaign = state.activeCampaignId;
      state.activeCampaignId = 'another-creator-campaign';
      final different = p.showFightCreator();
      await tester.pumpAndSettle();
      await _tap(tester, _key('plan-open'));
      await _waitFor(tester, () => _key('plan-notice').evaluate().isNotEmpty);
      expect(find.textContaining('Nessuna preparazione'), findsOneWidget);
      await _tap(tester, find.text('Chiudi').last);
      await different;
      state.activeCampaignId = campaign;
      final next = p.showFightCreator();
      await tester.pumpAndSettle();
      await _choose(tester, 'Bosco');
      expect(find.text('Scheda mancante · $stranger'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(_key('creator-prepare')).enabled,
        isFalse,
      );
      await _tap(tester, _key('plan-open'));
      await _waitFor(
        tester,
        () => find.text('Preparazioni private').evaluate().isNotEmpty,
      );
      await tester.pump(const Duration(milliseconds: 400));
      transport.authenticatedRole = 'coMaster';
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Preparazioni private'), findsNothing);
      expect(_key('creator-dialog'), findsNothing);
      await next;
      expect(file.readAsStringSync(), raw);
      expect(transport.snapshots, isEmpty);
      expect(transport.sheets, isEmpty);
      state.realtimeService = null;
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'Ritratti deduplicati, dati riservati esclusi e archivio incompleto protetto',
    (tester) async {
      final (state, p, transport) = await _master(tester, active: false);
      const second = 'WolfOcu:3690AA02';
      final image = base64Encode(img.encodePng(img.Image(width: 2, height: 2)));
      final first = state.schedePersonaggio.last as Map<String, dynamic>;
      first.addAll({
        'immaginePersonaggioBase64': image,
        'partyMembri': [
          {'name': 'PrivatePartyName'},
        ],
        'logEventi': ['PrivateLog'],
        'diarioPagine': ['PrivateDiary'],
        'relayRoomCode': 'PrivateCode',
        'oculumUsername': 'PrivateUsername',
        'draftNotes': ['PrivateDraft'],
      });
      state.schedePersonaggio.add(<String, dynamic>{
        ...first,
        'id': second,
        'sheetTag': second,
        'nome': 'Lupo 2',
        'currentHp': '5',
      });
      p.ensureSheetTags();
      final creator = p.showFightCreator();
      await tester.pumpAndSettle();
      await _tap(tester, _key('creator-sheet-$wolf'));
      await _tap(tester, _key('creator-sheet-$second'));
      await tester.enterText(_key('creator-name'), 'Branco');
      await _tap(tester, _key('plan-save'));
      await _saved(tester, 'Branco');
      await _tap(tester, _key('plan-copy'));
      await _saved(tester, 'Branco (2)');
      final file = _archive(await state.saveBlobDirectoryFuture as Directory);
      final raw = file.readAsStringSync();
      final archive = jsonDecode(raw) as Map;
      expect(archive['models'], hasLength(2));
      expect(archive['portraits'], hasLength(1));
      expect(image.allMatches(raw), hasLength(1));
      expect(raw, isNot(contains('Private')));
      expect(first['relayRoomCode'], 'PrivateCode');
      await _choose(tester, 'Branco');
      expect(find.textContaining('27 PV'), findsOneWidget);
      expect(find.textContaining('5 PV'), findsOneWidget);
      final corrupted = jsonEncode(archive..['portraits'] = {});
      file.writeAsStringSync(corrupted);
      await _tap(tester, _key('plan-copy'));
      await _waitFor(tester, () => _key('plan-notice').evaluate().isNotEmpty);
      expect(find.textContaining('Archivio non disponibile'), findsOneWidget);
      expect(file.readAsStringSync(), corrupted);
      expect(state.schedePersonaggio, hasLength(3));
      expect(transport.snapshots, isEmpty);
      expect(transport.sheets, isEmpty);
      await _tap(tester, find.text('Chiudi').last);
      await creator;
      state.realtimeService = null;
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'La preparazione rapida ricontrolla il Fight al clic e non altera il party',
    (tester) async {
      final (state, p, transport) = await _master(tester, active: false);
      final oldId = state.selectedMasterInitiativeGroupId;
      final snapshot = jsonEncode(state.schedePersonaggio);
      final creator = p.showFightCreator();
      await tester.pumpAndSettle();
      await _tap(tester, _key('creator-sheet-$wolf'));
      final prepare = _key('creator-prepare');
      expect(tester.widget<FilledButton>(prepare).enabled, isTrue);
      // A turn can start after rendering the UI and before dispatching the tap.
      state.masterInitiativeGroups.first['fightStarted'] = true;
      await _tap(tester, prepare);
      expect(tester.widget<FilledButton>(prepare).enabled, isFalse);
      expect(state.selectedMasterInitiativeGroupId, oldId);
      expect(jsonEncode(state.schedePersonaggio), snapshot);
      expect(state.masterInitiativeTokens, hasLength(1));
      expect(state.masterInitiativeGroups.first['fightStarted'], isTrue);
      await _tap(tester, find.text('Chiudi').last);
      await creator;
      state.masterInitiativeGroups.first['fightStarted'] = false;
      final next = p.showFightCreator();
      await tester.pumpAndSettle();
      await _tap(tester, _key('creator-sheet-$wolf'));
      await _tap(tester, prepare);
      expect(_key('creator-dialog'), findsNothing);
      await next;
      expect(state.selectedMasterInitiativeGroupId, isNot(oldId));
      expect(state.masterInitiativeGroups.last['published'], isFalse);
      expect(
        state.masterInitiativeTokens.any((m) => m['sheetTag'] == wolf),
        isTrue,
      );
      expect(jsonEncode(state.schedePersonaggio), snapshot);
      expect(transport.snapshots, isEmpty);
      expect(transport.sheets, isEmpty);
      state.realtimeService = null;
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Aggiorna rileva modifiche esterne sullo stesso ID e Copia conserva entrambe le versioni',
    (tester) async {
      final (state, p, transport) = await _master(tester, active: false);
      final creator = p.showFightCreator();
      await tester.pumpAndSettle();
      await _tap(tester, _key('creator-sheet-$wolf'));
      await tester.enterText(_key('creator-name'), 'Ponte');
      await _tap(tester, _key('plan-save'));
      await _saved(tester, 'Ponte');
      final file = _archive(await state.saveBlobDirectoryFuture as Directory);
      final data = jsonDecode(file.readAsStringSync()) as Map;
      data['plans'].first['training'] = true;
      final concurrent = jsonEncode(data);
      file.writeAsStringSync(concurrent);
      await _tap(tester, _key('plan-save'));
      await _waitFor(
        tester,
        () =>
            _key('plan-notice').evaluate().isNotEmpty ||
            _key('plan-confirm').evaluate().isNotEmpty,
      );
      expect(_key('plan-confirm'), findsNothing);
      expect(find.textContaining('modificata o rimossa'), findsOneWidget);
      expect(file.readAsStringSync(), concurrent);
      await _tap(tester, _key('plan-copy'));
      await _saved(tester, 'Ponte (2)');
      final copies = jsonDecode(file.readAsStringSync()) as Map;
      expect(copies['plans'], hasLength(2));
      expect(copies['plans'].last, data['plans'].first);
      expect(copies['plans'].first['training'], isFalse);
      expect(copies['models'], hasLength(1));
      // Another editor has since modified *only* the other plan.
      copies['plans'].last['name'] = 'Ponte nord';
      file.writeAsStringSync(jsonEncode(copies));
      await tester.enterText(_key('creator-name'), 'Ponte sud');
      await _tap(tester, _key('plan-save'));
      await _waitFor(tester, () => _key('plan-confirm').evaluate().isNotEmpty);
      await tester.pump(const Duration(milliseconds: 400));
      await _tap(tester, _key('plan-confirm'));
      await _saved(tester, 'Ponte sud');
      final saved = jsonDecode(file.readAsStringSync()) as Map;
      expect(saved['plans'].last, copies['plans'].last);
      expect(saved['plans'].first['name'], 'Ponte sud');
      await _tap(tester, find.text('Chiudi').last);
      await creator;
      expect(transport.snapshots, isEmpty);
      expect(transport.sheets, isEmpty);
      state.realtimeService = null;
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Meccanio e compagno alchemico restano legati al proprietario e non vengono duplicati',
    (tester) async {
      final (state, p, transport) = await _master(tester, active: false);
      final owner = p.ownerTag();
      final companion = state.schedePersonaggio.last as Map<String, dynamic>;
      companion.addAll({
        'nome': 'Meccanio',
        'tipoScheda': 'NPC',
        'monsterBookSourceId': 'meccanio',
        'meccanioOwnerTag': owner,
        'masterSideOverride': 'ally',
        'inMasterParty': true,
      });
      const second = 'GrifoneOcu:3690AA02';
      state.schedePersonaggio.add(<String, dynamic>{
        ...p.snapshot(),
        'nome': 'Compagno alchemico',
        'tipoScheda': 'NPC',
        'id': second,
        'sheetTag': second,
        'alchemyPet': 'griffin',
        'alchemyPetOwnerTag': owner,
        'masterSideOverride': 'ally',
        'inMasterParty': true,
      });
      p.ensureSheetTags();
      final creator = p.showFightCreator();
      await tester.pumpAndSettle();
      for (final (tag, name) in [
        (wolf, 'Meccanio'),
        (second, 'Compagno alchemico'),
      ]) {
        await tester.enterText(find.widgetWithText(TextField, 'Cerca'), name);
        await tester.pumpAndSettle();
        final row = _key('creator-sheet-$tag');
        if (tester.widget<CheckboxListTile>(row).value != true) {
          await _tap(tester, row);
        }
      }
      await tester.enterText(_key('creator-name'), 'Compagni');
      await _tap(tester, _key('plan-save'));
      await _saved(tester, 'Compagni');
      final file = _archive(await state.saveBlobDirectoryFuture as Directory);
      final data = jsonDecode(file.readAsStringSync()) as Map;
      expect(data['models'], isEmpty);
      expect(data['plans'].first['slots'].keys, containsAll([wolf, second]));
      await _choose(tester, 'Compagni');
      companion['currentHp'] = '18';
      final sheets = jsonEncode(state.schedePersonaggio);
      await _tap(tester, _key('creator-prepare'));
      expect(_key('creator-dialog'), findsNothing);
      await creator;
      expect(jsonEncode(state.schedePersonaggio), sheets);
      expect(
        state.masterInitiativeTokens.any((m) => m['sheetTag'] == wolf),
        isTrue,
      );
      expect(
        state.masterInitiativeTokens.any((m) => m['sheetTag'] == second),
        isTrue,
      );
      expect(transport.snapshots, isEmpty);
      expect(transport.sheets, isEmpty);
      state.realtimeService = null;
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Corregge anche una bozza vecchia senza duplicare Meccanio o attribuire il colpo precedente',
    (tester) async {
      final (state, p, transport) = await _master(tester, active: false);
      final owner = p.ownerTag();
      const previousKiller = 'OtherOcu:7777AA01';
      const oldReceipts = <String, dynamic>{
        'lastDamageSourceTag': previousKiller,
        'lastDamageTitleItemIds': ['old-title'],
        'lastDamagePowerRecord': {'value': 94},
        'lastPlanarFinisher': {'sourceTag': previousKiller},
        'receivedPartyQuestRewards': ['last-quest'],
      };
      final monster = state.schedePersonaggio.last as Map<String, dynamic>;
      monster.addAll({
        ...oldReceipts,
        'currentHp': '27',
        'scudo': '11',
        'scudoOculum': '8',
        'planarRuntime': <String, dynamic>{
          'rewardSupportOutbox': {
            'old': {'helper': previousKiller},
          },
          'customResource': 13,
        },
      });
      const wild = 'MeccanioOcu:3690AA02';
      state.schedePersonaggio.add(<String, dynamic>{
        ...p.snapshot(),
        'nome': 'Meccanio',
        'tipoScheda': 'NPC',
        'id': wild,
        'sheetTag': wild,
        'monsterBookSourceId': 'meccanio',
        'inMasterParty': false,
        'masterSideOverride': 'enemy',
      });
      p.ensureSheetTags();
      final creator = p.showFightCreator();
      await tester.pumpAndSettle();
      await _tap(tester, _key('creator-sheet-$wolf'));
      await _tap(tester, _key('creator-sheet-$wild'));
      await tester.enterText(_key('creator-name'), 'Fonte');
      await _tap(tester, _key('plan-save'));
      await _saved(tester, 'Fonte');
      final file = _archive(await state.saveBlobDirectoryFuture as Directory);
      final raw = file.readAsStringSync();
      expect(raw, isNot(contains(previousKiller)));
      expect(raw, isNot(contains('last-quest')));
      final archive = jsonDecode(raw) as Map;
      expect(
        archive['models'],
        hasLength(2),
        reason: 'Meccanio selvatico non ha proprietario',
      );
      await _tap(tester, find.text('Chiudi').last);
      await creator;

      // Rebuild an older, internally consistent archive. Its existing data
      // must not be changed merely by opening or preparing an encounter.
      final models = archive['models'] as Map;
      final legacy = archive['plans'].first as Map;
      legacy.remove('formation');
      expect(legacy.containsKey('quickAtStart'), isFalse);
      expect(legacy.containsKey('eivaField'), isFalse);
      final refs = legacy['models'] as Map;
      void previousModel(String tag, Map<String, dynamic> fields) {
        final model = models.remove(refs[tag]) as Map;
        model.addAll(fields);
        final digest = base64Url
            .encode(SHA256Digest().process(utf8.encode(jsonEncode(model))))
            .replaceAll('=', '');
        refs[tag] = digest;
        models[digest] = model;
      }

      previousModel(wolf, oldReceipts);
      previousModel(wild, {
        'alchemyPet': 'meccanio',
        'meccanioOwnerTag': owner,
      });
      final old = jsonEncode(archive);
      file.writeAsStringSync(old);
      state.schedePersonaggio.last.addAll(<String, dynamic>{
        'meccanioOwnerTag': owner,
        'alchemyPetOwnerTag': owner,
      });
      final next = p.showFightCreator();
      await tester.pumpAndSettle();
      await _choose(tester, 'Fonte');
      expect(_key('plan-monster-$wild'), findsNothing);
      await _tap(tester, _key('creator-prepare'));
      expect(_key('creator-dialog'), findsNothing);
      await next;
      expect(state.schedePersonaggio, hasLength(4));
      final draft = state.masterInitiativeGroups.last as Map;
      expect(draft['eivaQuickAtStart'], isNull);
      expect(draft['eivaField'], isNull);
      expect(
        state.schedePersonaggio.where((m) => m['meccanioOwnerTag'] == owner),
        hasLength(1),
      );
      final copy = state.schedePersonaggio.last as Map;
      expect(copy['sheetTag'], isNot(wolf));
      expect(copy['currentHp'], '27');
      expect(copy['scudo'], '11');
      expect(copy['scudoOculum'], '8');
      expect(copy['planarRuntime']['customResource'], 13);
      expect(copy['planarRuntime']['rewardSupportOutbox'], isNull);
      expect(
        oculumEncounterFinalKillerTag({
          'status': 'dead',
          'side': 'enemy',
          'sheetTag': copy['sheetTag'],
        }, sheet: copy),
        isEmpty,
      );
      for (final entry in oldReceipts.entries) {
        expect(copy.containsKey(entry.key), isFalse);
        expect(monster[entry.key], entry.value);
      }
      expect(file.readAsStringSync(), old);
      expect(transport.snapshots, isEmpty);
      expect(transport.sheets, isEmpty);
      state.realtimeService = null;
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'A 320 px il Master riapre i posti e lo sfondo, timer solo al primo avvio esplicito',
    (tester) async {
      final (state, p, transport) = await _master(tester, active: false);
      tester.view.physicalSize = const Size(320, 640);
      await tester.pump();
      const fox = 'FoxOcu:3690AA02';
      final first = state.schedePersonaggio.last as Map<String, dynamic>;
      state.schedePersonaggio.add(<String, dynamic>{
        ...first,
        'id': fox,
        'sheetTag': fox,
        'nome': 'Volpe',
        'currentHp': '23',
        'resilienza': '17',
        'planarRuntime': <String, dynamic>{
          'link': {'sourceTag': wolf, 'targetTag': fox},
        },
      });
      first['linkedEnemyTag'] = fox;
      first['planarRuntime'] = <String, dynamic>{
        'link': {'sourceTag': wolf, 'targetTag': fox},
      };
      p.ensureSheetTags();
      final live = p.ownerTag();
      final creator = p.showFightCreator();
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Cerca'), 'Lupo');
      await tester.pumpAndSettle();
      final guardians = find.text(
        'Includi i guardiani disponibili dei partecipanti',
      );
      await Scrollable.ensureVisible(tester.element(guardians));
      await tester.pumpAndSettle();
      await tester.drag(guardians, const Offset(0, -195));
      await tester.pumpAndSettle();
      await _tap(tester, _key('creator-sheet-$wolf'));
      await tester.enterText(find.widgetWithText(TextField, 'Cerca'), 'Volpe');
      await tester.pumpAndSettle();
      await _tap(tester, _key('creator-sheet-$fox'));
      await _tap(tester, _key('plan-field'));
      expect(tester.widget<SwitchListTile>(_key('plan-quick')).value, isFalse);
      await _tap(tester, _key('plan-quick'));
      await _tap(tester, _key('plan-up-$fox'));
      await _tap(tester, _key('plan-backdrop'));
      await _tap(tester, find.text('La chiusa di Eiva').last);
      await _tap(tester, _key('plan-field-apply'));
      await tester.enterText(_key('creator-name'), 'Ponte al tramonto');
      await _tap(tester, _key('plan-save'));
      await _saved(tester, 'Ponte al tramonto');
      final file = _archive(await state.saveBlobDirectoryFuture as Directory);
      final raw = file.readAsStringSync();
      final entry = (jsonDecode(raw) as Map)['plans'].single;
      expect(entry['eivaField'], 'eiva');
      expect(entry['quickAtStart'], isTrue);
      expect(
        entry['formation'].indexOf(fox),
        lessThan(entry['formation'].indexOf(wolf) as int),
      );
      expect(raw, isNot(contains('quickMode')));
      expect(raw, isNot(contains('passRevision')));
      expect(transport.snapshots, isEmpty);
      await _tap(tester, find.text('Chiudi').last);
      await creator;
      final next = p.showFightCreator();
      await tester.pumpAndSettle();
      await _choose(tester, 'Ponte al tramonto');
      await _tap(tester, _key('plan-field'));
      expect(tester.widget<SwitchListTile>(_key('plan-quick')).value, isTrue);
      expect(find.text('1. Volpe'), findsOneWidget);
      expect(find.text('2. Lupo'), findsOneWidget);
      await _tap(tester, find.text('Annulla').last);
      await _tap(tester, _key('creator-prepare'));
      await next;
      final group = state.masterInitiativeGroups.last as Map<String, dynamic>;
      expect(group['eivaField'], 'eiva');
      expect(group['eivaQuickAtStart'], isTrue);
      expect(group['fightStarted'], isNot(true));
      expect(group['published'], isFalse);
      expect(p.publicEncounter(group), isNot(contains('eivaQuickAtStart')));
      final copies = (state.schedePersonaggio as List).skip(3).cast<Map>();
      final newWolf = copies.singleWhere((s) => s['nome'] == 'Lupo');
      final newFox = copies.singleWhere((s) => s['nome'] == 'Volpe');
      expect(newWolf['sheetTag'], isNot(wolf));
      expect(newFox['sheetTag'], isNot(fox));
      expect(newWolf['linkedEnemyTag'], newFox['sheetTag']);
      for (final actor in [newFox, newWolf]) {
        expect(actor['planarRuntime']['link'], {
          'sourceTag': newWolf['sheetTag'],
          'targetTag': newFox['sheetTag'],
        });
      }
      expect(first['linkedEnemyTag'], fox);
      expect(state.schedePersonaggio.first['sheetTag'], live);
      final positions = {
        for (final token in state.masterInitiativeTokens as List)
          token['sheetTag']: token['eivaPosition'],
      };
      expect(
        positions[newFox['sheetTag']],
        lessThan(positions[newWolf['sheetTag']] as int),
      );
      final id = state.selectedMasterInitiativeGroupId as String;
      p.startFight(id);
      p.recordCurrentEncounter();
      final active = state.masterInitiativeGroups.last as Map<String, dynamic>;
      expect(active['eivaQuickAtStart'], isNull);
      final projection = p.publicEncounter(active);
      expect(projection['quickMode']['remaining'], 90);
      expect(projection['eivaField'], 'eiva');
      for (final token in active['tokens'] as List) {
        expect(token['eivaPosition'], positions[token['sheetTag']]);
      }
      final order = [
        for (final token in state.masterInitiativeTokens as List)
          token['sheetTag'],
      ];
      expect([for (final token in projection['tokens']) token['id']], order);
      expect(
        [for (final token in projection['tokens']) token['eivaPosition']],
        [for (final key in order) positions[key]],
      );
      final anonymous = (projection['tokens'] as List).singleWhere(
        (token) => token['id'] == newWolf['sheetTag'],
      );
      expect(anonymous['name'], '???');
      expect(anonymous['eivaPosition'], 1);
      final hidden = jsonDecode(jsonEncode(active)) as Map<String, dynamic>;
      for (final key in ['hidden', 'forgottenByBalena']) {
        hidden['tokens'][0][key] = true;
        expect(
          p.publicEncounter(hidden)['tokens'][0].containsKey('eivaPosition'),
          isFalse,
        );
        hidden['tokens'][0].remove(key);
      }
      p.startFight(id);
      expect(
        p.publicEncounter(state.masterInitiativeGroups.last)['quickMode'],
        isNull,
      );
      expect(file.readAsStringSync(), raw);
      expect(transport.snapshots, isEmpty);
      expect(transport.sheets, isEmpty);
      state.realtimeService = null;
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Solo dati del nemico. Niente profili, permessi, crediti o turni e nessuna copia di PG nemico',
    (tester) async {
      final (state, p, transport) = await _master(tester, active: false);
      const hero = 'HeroOcu:3690AA03';
      final first = state.schedePersonaggio.last as Map<String, dynamic>;
      first.addAll({
        'spriteAssetPath': '/home/PrivateOwner/art.png',
        'homeArtworkChoice': 'PrivateArt',
        'primaryColor': 4291237654,
        'campaignDifficulty': 'PrivateLevel',
        'personalRecipes': ['PrivateRecipes'],
        'referenceOculumFlames': 'PrivateColours',
        'partyChest': {'name': 'PrivateChest'},
        'masterInitiativeGroups': ['PrivateTurn'],
        'currentVolonta': '4',
        'scudo': '22',
        'skillActivationSpentResources': {'id': 9},
        'firstKillPending': {'sourceTag': hero},
        'firstKillRolls': {'source': 'PrivateAward'},
        'playerReportedTurn': 33,
        'actionUsed': true,
        'reactionUsed': 1,
        'passRevision': 4,
        'quickMode': {'remaining': 3},
        'coMasterCanSetCoMaster': true,
        'monsterBookApprovedScope': 'PrivateScope',
        'monsterBookApproved': true,
        'masterOnlyDraft': false,
        'planarRuntime': {
          'isMaster': true,
          'campaignSecret': 'PrivateCampaign',
          'creationProfile': {'name': 'PrivateProfile'},
          'referenceTurnStamp': 'PrivateTurn',
          'auraExactObservers': {'PrivatePlayer': true},
          'creationDraft': {'name': 'PrivateUser'},
          'doppelgangerForm': {'targetName': 'PrivateHero'},
          'eyeMemoryNotes': 'PrivateNotes',
          'firstKillPending': {'xp': 33},
          'external': '392-AJ32',
          'logged': {'primaryColor': 'PrivateColour'},
          'scostuRifleAmmo': 3,
          'another': {
            'sourceTag': hero,
            'hookReceipts': ['PrivateGrant'],
          },
        },
      });
      state.schedePersonaggio.add(<String, dynamic>{
        ...p.snapshot(),
        'id': hero,
        'sheetTag': hero,
        'nome': 'PrivateHero',
        'tipoScheda': 'PG',
        'masterSideOverride': 'enemy',
        'inMasterParty': false,
        'monsterBookSourceId': 'npc',
      });
      p.ensureSheetTags();
      final creator = p.showFightCreator();
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Cerca'), 'Lupo');
      await tester.pumpAndSettle();
      await _tap(tester, _key('creator-sheet-$wolf'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Cerca'),
        'PrivateHero',
      );
      await tester.pumpAndSettle();
      await _tap(tester, _key('creator-sheet-$hero'));
      await tester.enterText(_key('creator-name'), 'Forte');
      await _tap(tester, _key('plan-save'));
      await _saved(tester, 'Forte');
      final file = _archive(await state.saveBlobDirectoryFuture as Directory);
      final raw = file.readAsStringSync();
      final archive = jsonDecode(raw) as Map;
      expect(archive['models'], hasLength(1));
      expect(archive['plans'].single['slots'][hero], 'enemy');
      final model = archive['models'].values.single;
      expect(model['planarRuntime']['scostuRifleAmmo'], 3);
      expect(model['planarRuntime']['external'], isNull);
      expect(model['planarRuntime']['firstKillPending'], isNull);
      expect(model['currentVolonta'], '4');
      expect(model['scudo'], '22');
      expect(raw, isNot(contains('Private')));
      expect(jsonEncode(model), isNot(contains(hero)));
      for (final key in [
        'firstKillPending',
        'firstKillRolls',
        'primaryColor',
        'playerReportedTurn',
        'actionUsed',
        'reactionUsed',
        'skillActivationSpentResources',
        'coMasterCanSetCoMaster',
        'passRevision',
        'quickMode',
        'monsterBookApproved',
      ]) {
        expect(model.containsKey(key), isFalse, reason: key);
      }
      await _tap(tester, find.text('Chiudi').last);
      await creator;
      expect(transport.snapshots, isEmpty);
      expect(transport.sheets, isEmpty);
      state.realtimeService = null;
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'L’ordine dei posti cambia solo la disposizione. Turno e lato del giocatore restano indipendenti',
    (tester) async {
      _stubArtwork(tester);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      const actors = [
        Fighter(
          id: 'hero',
          name: 'Eroe',
          team: 'ally',
          teamName: 'Guardie',
          color: Colors.green,
        ),
        Fighter(
          id: 'fox',
          name: 'Volpe',
          team: 'enemy',
          teamName: 'Branco',
          color: Colors.red,
        ),
        Fighter(
          id: 'wolf',
          name: 'Lupo',
          team: 'enemy',
          teamName: 'Branco',
          color: Colors.red,
        ),
      ];
      final prefs = FightSettings()
        ..flame = false
        ..motion = false
        ..music = 0
        ..fx = 0;
      addTearDown(prefs.dispose);
      Offset center(String id) => tester.getCenter(
        find.byWidgetPredicate((w) => w is Positioned && w.key == ValueKey(id)),
      );
      for (final viewer in ['ally', 'enemy']) {
        for (final reverse in [false, true]) {
          await tester.pumpWidget(
            MaterialApp(
              home: EivaStage(
                viewerTeam: viewer,
                actors: actors,
                active: 'hero',
                round: 1,
                events: const [],
                onTap: (_) {},
                previewSettings: prefs,
                formationOrder: reverse
                    ? const {'wolf': 0, 'fox': 1}
                    : const {},
              ),
            ),
          );
          await tester.pump();
          final wolfFirst = center('wolf').dy < center('fox').dy;
          expect(wolfFirst, reverse);
          expect(center('hero').dx < center('fox').dx, viewer == 'ally');
          final timeline = find.byWidgetPredicate(
            (w) => w is Row && w.key == const ValueKey('hero'),
          );
          expect(
            tester
                .widgetList<Text>(
                  find.descendant(of: timeline, matching: find.byType(Text)),
                )
                .map((w) => w.data),
            ['PRIMA', 'Lupo', 'IN TURNO', 'Eroe', 'DOPO', 'Volpe'],
          );
        }
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Un nome già usato conserva la versione salvata. Cambio di ruolo chiude anche il campo',
    (tester) async {
      final (state, p, transport) = await _master(tester, active: false);
      final creator = p.showFightCreator();
      await tester.pumpAndSettle();
      await _tap(tester, _key('creator-sheet-$wolf'));
      await tester.enterText(_key('creator-name'), 'Ponte nord');
      await _tap(tester, _key('plan-save'));
      await _saved(tester, 'Ponte nord');
      final file = _archive(await state.saveBlobDirectoryFuture as Directory);
      final raw = file.readAsStringSync();
      await _tap(tester, find.text('Chiudi').last);
      await creator;
      final next = p.showFightCreator();
      await tester.pumpAndSettle();
      await _tap(tester, _key('creator-sheet-$wolf'));
      await tester.enterText(_key('creator-name'), '  pOnte    NORD ');
      await _tap(tester, _key('plan-save'));
      await _waitFor(tester, () => _key('plan-notice').evaluate().isNotEmpty);
      expect(find.textContaining('Nome già usato'), findsOneWidget);
      expect(file.readAsStringSync(), raw);
      await _tap(tester, _key('plan-field'));
      await _tap(tester, _key('plan-quick'));
      await _tap(tester, find.text('Annulla').last);
      await _tap(tester, _key('plan-field'));
      expect(tester.widget<SwitchListTile>(_key('plan-quick')).value, isFalse);
      transport.authenticatedRole = 'coMaster';
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 400));
      expect(_key('plan-field-dialog'), findsNothing);
      expect(_key('creator-dialog'), findsNothing);
      await next;
      expect(file.readAsStringSync(), raw);
      expect(transport.snapshots, isEmpty);
      expect(transport.sheets, isEmpty);
      state.realtimeService = null;
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'La Balena impedisce di ricreare un’identità dimenticata con un nuovo tag',
    (tester) async {
      final (state, p, transport) = await _master(tester, active: false);
      final creator = p.showFightCreator();
      await tester.pumpAndSettle();
      await _tap(tester, _key('creator-sheet-$wolf'));
      await tester.enterText(_key('creator-name'), 'Grotta');
      await _tap(tester, _key('plan-save'));
      await _saved(tester, 'Grotta');
      final file = _archive(await state.saveBlobDirectoryFuture as Directory);
      final raw = file.readAsStringSync();
      await _tap(tester, _key('plan-field'));
      expect(find.text('1. Lupo'), findsOneWidget);
      p.partyChestSnapshot();
      state.partyChestCampaigns[p
          .permissionCampaignId]['forgottenCharacterTags'] = [
        wolf,
      ];
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 400));
      expect(_key('plan-field-dialog'), findsNothing);
      expect(_key('creator-dialog'), findsNothing);
      await creator;
      final next = p.showFightCreator();
      await tester.pumpAndSettle();
      await _choose(tester, 'Grotta');
      expect(_key('plan-monster-$wolf'), findsNothing);
      expect(find.textContaining('Lupo'), findsNothing);
      await _tap(tester, _key('plan-field'));
      expect(find.text('1. Identità dimenticata'), findsOneWidget);
      await _tap(tester, find.text('Annulla').last);
      await _tap(tester, _key('creator-prepare'));
      expect(_key('creator-dialog'), findsNothing);
      await next;
      expect(state.schedePersonaggio, hasLength(2));
      expect(file.readAsStringSync(), raw);
      expect(transport.snapshots, isEmpty);
      expect(transport.sheets, isEmpty);
      state.realtimeService = null;
      await closeFixture(tester, p);
    },
  );
}
