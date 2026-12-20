import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_realtime_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'oculum_escape_provoker_test.dart' as fixtures;
import 'oculum_october27_resources_test.dart' show closeFixture;

class _AssignmentTransport extends OculumRealtimeService {
  _AssignmentTransport(this.user, {bool master = false})
    : super(
        roomId: 'assignment-test',
        playerName: 'Test',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = master ? 'master' : 'player';
  }
  final String user;
  bool connected = true;
  @override
  bool get isConnected => connected;
  @override
  String? get authenticatedUserId => connected ? user : null;
}

Map<String, dynamic> receipt(String tag) => {
  'room_id': 'room',
  'transfer_id': '00000000-0000-4000-8000-000000000001',
  'sheet_tag': tag.toUpperCase(),
  'source_user_id': 'master-user',
  'target_user_id': 'player-user',
  'source_name': 'Master',
  'target_name': 'Player',
  'sheet_name': 'Gift',
  'campaign_id': 'c',
  'campaign_name': 'Campaign',
  'created_at': '2026-10-27T12:00:00Z',
};

void main() {
  Future<bool?> applyAndPump(
    WidgetTester tester,
    Future<bool> Function() action,
  ) async {
    bool? result;
    Object? error;
    var done = false;
    unawaited(
      action().then(
        (value) {
          result = value;
          done = true;
        },
        onError: (Object e) {
          error = e;
          done = true;
        },
      ),
    );
    final watch = Stopwatch()..start();
    while (!done && watch.elapsed < const Duration(seconds: 10)) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    if (error != null) throw error!;
    expect(
      done,
      isTrue,
      reason:
          'Assignment save did not finish while native I/O and UI microtasks were pumped.',
    );
    return result;
  }

  Future<void> prepareSave(WidgetTester tester, dynamic state) async {
    final p = OculumPerformanceProbe(state);
    final original = p.snapshot();
    p.cancelPendingSave();
    await applyAndPump(tester, () => p.initialSheetLoad().then((_) => true));
    await tester.runAsync(() async {
      final prefs = await SharedPreferences.getInstance();
      final directory = Directory(
        'build/assignment-save-${DateTime.now().microsecondsSinceEpoch}',
      )..createSync(recursive: true);
      state.sharedPreferencesFuture = Future<SharedPreferences>.value(prefs);
      state.saveBlobDirectoryFuture = Future<Directory>.value(directory);
    });
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    state.schedePersonaggio
      ..clear()
      ..add(original);
    state.schedaCorrente = 0;
    p.load(original);
    state.datiCaricati = true;
  }

  Map<String, dynamic> played() {
    final pg = OculusV2.create(
      name: 'Ivo',
      firstSkill: 0,
      specialties: ['Riflessi', 'Tenuta'],
    );
    pg.data['notes'] = 'Diario del PG';
    pg.data['clone'] = true;
    pg.data['tokenUsed'] = true;
    pg.data['extra'] = {'custom': 7};
    pg.kills.add({
      'id': 'solo-master',
      'd6': 4,
      'prize': 'Spina',
      'stored': 'Spina',
    });
    pg.changeItem('Spina', 1);
    return pg.data;
  }

  test(
    'Oculus II · il registro non viaggia in assegnazioni, party annidato o modifiche remote',
    () {
      final pg = played();
      final own = <String, dynamic>{
        'sheetTag': 'PG',
        'oculusModData': pg,
        'partyMembri': [
          {'sheetTag': 'B', 'oculusModData': pg},
        ],
      };
      final saved = jsonEncode(own);
      final assigned = oculumAssignedLocalSheet(receipt('PG'), own);
      expect(jsonEncode(assigned), isNot(contains('solo-master')));
      expect(jsonEncode(own), saved);
      final copy = assigned['oculusModData'];
      expect(copy['kills'], isEmpty);
      expect(copy['bag'], {'Spina': 1});
      expect(copy['notes'], 'Diario del PG');
      expect(copy['extra'], {'custom': 7});
      final pg2 = OculusV2.restore(copy);
      expect(pg2.changeItem('Spina', -1), isTrue);
      final spent = {'oculusModData': pg2.data};
      final incoming = {'oculusModData': pg, 'currentHp': '6'};
      expect(oculumRealtimeBuildSheetPatch(spent, incoming), {
        'currentHp': '6',
      });
      expect(oculumRealtimeAppliedPatchKeys(spent, incoming), ['currentHp']);
      for (var i = 0; i < 2; i++) {
        final result = oculumRealtimeMergeSheetPatch(spent, incoming);
        expect(result['oculusModData'], pg2.data);
        expect(result['oculusModData']['bag'], isEmpty);
      }
      expect(
        oculumRealtimeMergeSheetPatch(own, {
          'oculusModData': null,
        })['oculusModData'],
        pg,
      );
      final legacy = <String, dynamic>{
        'name': 'Ivo storico',
        'kills': ['campo personale'],
      };
      final historic = {'sheetTag': 'V1', 'oculusModData': legacy};
      expect(
        oculumAssignedLocalSheet(receipt('V1'), historic)['oculusModData'],
        legacy,
      );
      expect(oculumRealtimeBuildSheetPatch({}, historic), {
        'oculusModData': legacy,
      });
    },
  );

  testWidgets(
    'Oculus II · il Master conserva il registro locale dopo assegnazione e aggiornamento dal PG',
    (tester) async {
      final (s, p) = await fixtures.mountFight(tester);
      await prepareSave(tester, s);
      final master = _AssignmentTransport('master-user', master: true);
      s.realtimeService = master;
      s.activeGameMod = 'oculus';
      s.oculusModData = played();
      p.saveSheet();
      final tag = p.ownerTag();
      final item = receipt(tag);
      final body = p.assignmentBody(0);
      expect(body['oculusModData']['kills'], isEmpty);
      expect(body['oculusModData']['bag'], {'Spina': 1});
      final original = played()['kills'];
      expect(s.oculusModData['kills'], original);
      expect(
        await applyAndPump(
          tester,
          () => p.applyAssignment(item, body, preserveCopy: false),
        ),
        isTrue,
      );
      expect(s.schedePersonaggio.single['oculusModData']['kills'], original);
      expect(
        s.realtimeSharedSheets.single['sheet']['oculusModData']['kills'],
        isEmpty,
      );
      final packet = <String, dynamic>{
        'senderRole': 'player',
        'ownerTag': tag,
        'sheetId': tag,
        'authenticatedUserId': 'player-user',
        'campaignId': 'c',
        'sentAt': DateTime.now().add(const Duration(days: 2)).toIso8601String(),
        'sheet': {
          ...body,
          'oculusModData': {
            ...body['oculusModData'] as Map,
            'notes': 'Prosegue il viaggio',
            'bag': {},
            'kills': [
              {'id': 'foreign-private'},
            ],
          },
        },
      };
      expect(p.receiveStaffSheet(packet), isTrue);
      expect(s.schedePersonaggio, hasLength(1));
      expect(s.oculusModData['kills'], original);
      expect(s.oculusModData['bag'], isEmpty);
      expect(s.oculusModData['notes'], 'Prosegue il viaggio');
      expect(
        jsonEncode(s.realtimeSharedSheets),
        isNot(contains('foreign-private')),
      );
      expect(jsonEncode(p.firstKillSafeCopy()), isNot(contains('solo-master')));
      // Una vista ridotta senza la mod e la successiva scheda completa,
      // entrambe per lo stesso utente, tag e campagna.
      expect(
        p.receiveStaffSheet({
          ...packet,
          'sentAt': DateTime.now()
              .add(const Duration(days: 3))
              .toIso8601String(),
          'sheet': {'id': tag, 'sheetTag': tag, 'nome': 'Ivo'},
        }),
        isTrue,
      );
      expect(jsonEncode(p.firstKillSafeCopy()), isNot(contains('solo-master')));
      expect(
        p.receiveStaffSheet({
          ...packet,
          'sentAt': DateTime.now()
              .add(const Duration(days: 4))
              .toIso8601String(),
        }),
        isTrue,
      );
      expect(s.oculusModData['kills'], original);
      expect(
        await applyAndPump(tester, () => p.save().then((_) => true)),
        isTrue,
      );
      final saved = await tester.runAsync(p.savedRaw);
      expect(saved, contains('solo-master'));
      expect(saved, contains(oculumSheetAssignmentReceipt(item, local: false)));
      expect(
        await applyAndPump(
          tester,
          () => p.applyAssignment(item, body, preserveCopy: false),
        ),
        isTrue,
      );
      expect(s.schedePersonaggio, hasLength(1));
      expect(s.oculusModData['bag'], isEmpty);
      expect(s.oculusModData['kills'], original);
      final returned = {
        ...item,
        'transfer_id': 'ritorno',
        'source_user_id': 'player-user',
        'target_user_id': 'master-user',
      };
      expect(
        await applyAndPump(
          tester,
          () => p.applyAssignment(
            returned,
            Map<String, dynamic>.from(packet['sheet'] as Map),
            preserveCopy: true,
          ),
        ),
        isTrue,
      );
      expect(s.schedePersonaggio.first['realtimeSharedSheet'], isNot(true));
      expect(s.oculusModData['kills'], original);
      expect(s.oculusModData['bag'], isEmpty);
      expect(s.oculusModData['notes'], 'Prosegue il viaggio');
      s.realtimeService = null;
      await master.dispose();
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Oculus II · consegna ripetuta, destinatario, riassegnazione e zaino consumato',
    (tester) async {
      final (s, p) = await fixtures.mountFight(tester);
      await prepareSave(tester, s);
      const tag = 'GiftOcu:3690TEST';
      final item = receipt(tag);
      final body = p.snapshot()
        ..addAll({
          'sheetTag': tag,
          'id': tag,
          'activeGameMod': 'oculus',
          'oculusModData': played(),
        });
      final stranger = _AssignmentTransport('altra-persona', master: true);
      s.realtimeService = stranger;
      expect(
        await applyAndPump(tester, () => p.applyAssignment(item, body)),
        isFalse,
      );
      final player = _AssignmentTransport('player-user');
      s.realtimeService = player;
      expect(
        await applyAndPump(tester, () => p.applyAssignment(item, body)),
        isTrue,
      );
      final local = s.schedePersonaggio.last;
      expect(local['oculusModData']['kills'], isEmpty);
      final pg = OculusV2.restore(local['oculusModData']);
      expect(pg.changeItem('Spina', -1), isTrue);
      local['oculusModData'] = pg.data;
      expect(
        await applyAndPump(tester, () => p.applyAssignment(item, body)),
        isTrue,
      );
      expect(s.schedePersonaggio, hasLength(2));
      expect(s.schedePersonaggio.last['oculusModData']['bag'], isEmpty);
      final next = {...item, 'transfer_id': 'seconda'};
      expect(
        await applyAndPump(
          tester,
          () => p.applyAssignment(next, body, preserveCopy: false),
        ),
        isFalse,
      );
      expect(s.schedePersonaggio.last['oculusModData']['bag'], isEmpty);
      final handoff = p.assignmentBody(1);
      expect(handoff['oculusModData']['notes'], 'Diario del PG');
      expect(handoff['oculusModData']['kills'], isEmpty);
      expect(handoff['oculusModData']['bag'], isEmpty);
      expect(handoff.containsKey('sheetAssignmentReceipt'), isFalse);
      final received = oculumAssignedLocalSheet({
        ...next,
        'target_user_id': 'nuovo-pg',
      }, handoff);
      expect(received['sheetAssignmentOwnerUserId'], 'nuovo-pg');
      expect(received['oculusModData']['bag'], isEmpty);
      expect(received['oculusModData']['tokenUsed'], isTrue);
      s.realtimeService = null;
      await stranger.dispose();
      await player.dispose();
      await closeFixture(tester, p);
    },
  );

  test(
    'local assignment preserves identity, customized rules, images and reward receipts',
    () {
      final raw = <String, dynamic>{
        'id': 'Gift-1',
        'sheetTag': 'Gift-1',
        'nome': 'Gift',
        'realtimeSharedSheet': true,
        'realtimeOwnerName': 'Old owner',
        'imageBase64': 'unchanged-pixels',
        'claimedEncounterRewardIds': ['fight-once'],
        'magicalLuckCriticalIds': ['crit-once'],
        'customData': {
          'cost': '2 Resilienza',
          'duration': 4,
          'minimum': 1,
          'maximum': 6,
        },
      };
      final copy = oculumAssignedLocalSheet(receipt('Gift-1'), raw);
      expect(copy['id'], 'Gift-1');
      expect(copy['sheetTag'], 'Gift-1');
      expect(copy['imageBase64'], raw['imageBase64']);
      expect(copy['customData'], raw['customData']);
      expect(
        copy['claimedEncounterRewardIds'],
        raw['claimedEncounterRewardIds'],
      );
      expect(copy['magicalLuckCriticalIds'], raw['magicalLuckCriticalIds']);
      expect(copy.keys.any((key) => key.startsWith('realtime')), isFalse);
      expect(copy['sheetAssignmentOwnerUserId'], 'player-user');
      expect(raw['realtimeSharedSheet'], isTrue);
      expect(
        () => oculumAssignedLocalSheet(receipt('OTHER'), raw),
        throwsFormatException,
      );
    },
  );
  testWidgets(
    'every sheet starts unchecked and confirmation needs both a recipient and a selection',
    (tester) async {
      final (state, p) = await fixtures.mountFight(tester);
      await prepareSave(tester, state);
      final transport = _AssignmentTransport('master-user', master: true);
      state.realtimeService = transport;
      state.realtimeUsers = <Map<String, dynamic>>[
        {
          'userId': 'player-user',
          'role': 'player',
          'playerName': 'Recipient',
          'sheetAssignmentVersion': 1,
        },
      ];
      Future<void> open() async {
        unawaited(p.showAssignSheets());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
      }

      await open();
      expect(
        tester.widgetList<CheckboxListTile>(find.byType(CheckboxListTile)),
        everyElement(
          isA<CheckboxListTile>().having((box) => box.value, 'selected', false),
        ),
      );
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('confirm_assign_sheets')),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.byKey(const ValueKey('assignment_recipient')));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.text('Recipient').last);
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('confirm_assign_sheets')),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.byType(CheckboxListTile).first);
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('confirm_assign_sheets')),
            )
            .onPressed,
        isNotNull,
      );
      await tester.tap(find.widgetWithText(TextButton, 'Chiudi').last);
      await tester.pump(const Duration(milliseconds: 250));
      await open();
      expect(
        tester.widgetList<CheckboxListTile>(find.byType(CheckboxListTile)),
        everyElement(
          isA<CheckboxListTile>().having((box) => box.value, 'selected', false),
        ),
      );
      await tester.tap(find.widgetWithText(TextButton, 'Chiudi').last);
      await tester.pump(const Duration(milliseconds: 250));
      state.realtimeService = null;
      await transport.dispose();
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'recipient saves a local sheet once; a refused conflicting import preserves existing data',
    (tester) async {
      final (state, p) = await fixtures.mountFight(tester);
      final transport = _AssignmentTransport('player-user');
      await prepareSave(tester, state);
      // A receipt without an authenticated session must not touch the roster.
      final body = p.snapshot()
        ..['id'] = 'GiftOcu:3690TEST'
        ..['sheetTag'] = 'GiftOcu:3690TEST'
        ..['nome'] = 'Gift';
      body['claimedEncounterRewardIds'] = ['previous-award'];
      body['scudoCritico'] = '8';
      final item = receipt('GiftOcu:3690TEST');
      final beforeConnect = jsonEncode(state.schedePersonaggio);
      expect(
        await applyAndPump(tester, () => p.applyAssignment(item, body)),
        isFalse,
      );
      expect(jsonEncode(state.schedePersonaggio), beforeConnect);
      state.realtimeService = transport;
      expect(
        await applyAndPump(tester, () => p.applyAssignment(item, body)),
        isTrue,
      );
      final gifts = (state.schedePersonaggio as List)
          .where((s) => s['sheetTag'] == 'GiftOcu:3690TEST')
          .toList();
      expect(gifts, hasLength(1));
      expect(gifts.single['realtimeSharedSheet'], isNot(true));
      expect(gifts.single['claimedEncounterRewardIds'], ['previous-award']);
      expect(gifts.single['scudoCritico'], '3');
      expect(body['scudoCritico'], '8');
      final saved = await tester.runAsync(p.savedRaw);
      expect(saved, contains(oculumSheetAssignmentReceipt(item, local: true)));
      expect(
        await applyAndPump(tester, () => p.applyAssignment(item, body)),
        isTrue,
      );
      expect(
        (state.schedePersonaggio as List).where(
          (s) => s['sheetTag'] == 'GiftOcu:3690TEST',
        ),
        hasLength(1),
      );
      final collision = {
        ...receipt(p.ownerTag()),
        'transfer_id': 'another-transfer',
      };
      final before = jsonEncode(p.snapshot());
      final count = (state.schedePersonaggio as List).length;
      expect(
        await applyAndPump(
          tester,
          () => p.applyAssignment(collision, p.snapshot(), preserveCopy: false),
        ),
        isFalse,
      );
      expect((state.schedePersonaggio as List).length, count);
      expect(jsonEncode(p.snapshot()), before);
      state.realtimeService = null;
      await transport.dispose();
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'Account lost during conflict confirmation leaves the owned sheet intact',
    (tester) async {
      final (state, p) = await fixtures.mountFight(tester);
      await prepareSave(tester, state);
      final transport = _AssignmentTransport('player-user');
      state.realtimeService = transport;
      try {
        final tag = p.ownerTag();
        final body = p.snapshot()..['nome'] = 'Gift';
        final item = receipt(tag);
        final pending = p.applyAssignment(item, body);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        final accept = find.widgetWithText(
          FilledButton,
          'Conserva copia e ricevi',
        );
        expect(accept, findsOneWidget);
        final before = jsonEncode(state.schedePersonaggio);
        transport.connected = false;
        await tester.tap(accept);
        await tester.pump(const Duration(milliseconds: 300));
        expect(await applyAndPump(tester, () => pending), isFalse);
        expect(jsonEncode(state.schedePersonaggio), before);
        expect(state.schedePersonaggio.first['sheetAssignmentReceipt'], isNull);
        transport.connected = true;
        expect(
          await applyAndPump(
            tester,
            () => p.applyAssignment(item, body, preserveCopy: true),
          ),
          isTrue,
        );
        expect(state.schedePersonaggio, hasLength(2));
        expect(
          state.schedePersonaggio.first['sheetAssignmentReceipt'],
          oculumSheetAssignmentReceipt(item, local: true),
        );
        expect(state.schedePersonaggio.last['sheetTag'], isNot(tag));
      } finally {
        state.realtimeService = null;
        await transport.dispose();
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets(
    'Master moves the given sheet into Online only after verified saving',
    (tester) async {
      final (state, p) = await fixtures.mountFight(tester);
      final transport = _AssignmentTransport('master-user', master: true);
      await prepareSave(tester, state);
      // Loading a store invalidates any previous room, even before first use.
      state.realtimeService = transport;
      final tag = p.ownerTag();
      final item = receipt(tag);
      state.scudoCriticoController.text = '3';
      final body = p.assignmentBody(0)..['scudoCritico'] = '11';
      expect(
        await applyAndPump(
          tester,
          () => p.applyAssignment(item, body, preserveCopy: false),
        ),
        isTrue,
      );
      expect((state.schedePersonaggio as List), hasLength(1));
      expect(state.schedePersonaggio[0]['realtimeSharedSheet'], isTrue);
      expect(state.schedePersonaggio[0]['realtimeSourceSheetTag'], tag);
      expect(
        state.sheetSidebarPlacements[tag]['folder'],
        'oculum_received_online_sheets',
      );
      expect((state.realtimeSharedSheets as List), hasLength(1));
      expect(state.schedePersonaggio[0]['scudoCritico'], '3');
      expect(state.realtimeSharedSheets.single['sheet']['scudoCritico'], '3');
      expect(body['scudoCritico'], '11');
      final saved = await tester.runAsync(p.savedRaw);
      expect(saved, contains(oculumSheetAssignmentReceipt(item, local: false)));
      state.realtimeService = null;
      await transport.dispose();
      await closeFixture(tester, p);
    },
  );
}
