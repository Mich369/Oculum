import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/stage.dart';
import 'package:oculum/main.dart' show oculumFightGraphicsEnabled;
import 'package:oculum/services/oculum_encounter_visibility.dart';
import 'oculum_eiva_integration_test.dart' show openEivaForTest;
import 'oculum_october27_resources_test.dart' show closeFixture;

Map<String, dynamic> packet(String image) => {
  'senderRole': 'master',
  'authenticatedRole': 'master',
  'fromMaster': true,
  'masterParty': true,
  'targetAudience': 'players_enemy_tokens',
  'authenticatedUserId': 'verified',
  'sessionId': 'sending',
  'campaignId': 'camp',
  'sheetId': 'PARTNER',
  'ownerTag': 'PARTNER',
  'sentAt': '2026-10-25T13:03:00Z',
  'sheet': <String, dynamic>{
    'id': 'PARTNER',
    'sheetTag': 'PARTNER',
    'nome': 'Compagno',
    'inMasterParty': true,
    'realtimeRestrictedByMaster': true,
    'immaginePersonaggioBase64': image,
  },
};

void main() {
  test(
    'Only a matching authenticated live public token can provide an image',
    () {
      final raw = 'A' * 4100;
      final token = <String, dynamic>{
        'id': 'PARTNER',
        'name': 'Compagno',
        'imageBase64': '',
      };
      final entry = <String, dynamic>{'key': 'untouched'};
      String get({
        Map<String, dynamic>? actual,
        String viewer = 'viewing',
        String master = 'sending',
        String uid = 'verified',
        String campaign = 'camp',
        Map<String, dynamic>? record,
      }) => oculumPublicPawnPortrait(
        record ?? entry,
        actual ?? token,
        viewerSession: viewer,
        masterSession: master,
        masterUser: uid,
        campaign: campaign,
      );
      void grant(Map<String, dynamic> p) =>
          oculumAcceptPublicPawnPortrait(entry, p, 'viewing');
      expect(get(), isEmpty);
      grant(packet(raw));
      expect(get(), raw);
      expect(jsonEncode(entry), '{"key":"untouched"}');
      expect(get(record: Map.of(entry)), isEmpty);
      expect(get(viewer: 'other'), isEmpty);
      expect(get(master: 'stale'), isEmpty);
      expect(get(uid: 'other'), isEmpty);
      expect(get(campaign: 'other'), isEmpty);
      for (final change in <Map<String, dynamic>>[
        {'hidden': true},
        {'visible': false},
        {'outsideFight': true},
        {'status': 'fled'},
        {'status': 'expired'},
        {'temporaryTurn': true},
        {'duplicateAction': true},
        {'healthLabel': '???'},
        {'monsterBookId': 'il_doppione'},
        {'forgottenByBalena': true},
        {'id': 'OTHER'},
        {'sheetTag': 'OTHER'},
        {'name': '???'},
        {'name': 'alias'},
        {'imageBase64': 'existing'},
      ]) {
        expect(
          get(actual: {...token, ...change}),
          isEmpty,
          reason: change.toString(),
        );
      }
      for (final change in <Map<String, dynamic>>[
        {'targetAudience': 'staff_turn_order'},
        {'targetAudience': 'players_party_full'},
        {'senderRole': 'fullShare'},
        {'authenticatedRole': 'player'},
        {'authenticatedUserId': ''},
        {'sessionId': ''},
        {'masterParty': false},
        {'fromMaster': false},
        {'ownerTag': 'OTHER'},
        {'sheetId': 'OTHER'},
      ]) {
        grant({...packet(raw), ...change});
        expect(get(), isEmpty, reason: change.toString());
      }
      for (final change in <Map<String, dynamic>>[
        {'inMasterParty': false},
        {'realtimeRestrictedByMaster': false},
        {'sheetTag': 'OTHER'},
        {'id': 'OTHER'},
        {'forgottenByBalena': true},
        {'immaginePersonaggioBase64': ''},
        {'nome': '???'},
      ]) {
        final p = packet(raw);
        (p['sheet'] as Map).addAll(change);
        grant(p);
        expect(get(), isEmpty, reason: change.toString());
      }
      grant(packet('A' * 4096));
      expect(get(), isEmpty);
      grant(packet('A' * (12 * 1024 * 1024 + 1)));
      expect(get(), isEmpty);
    },
  );

  testWidgets(
    'Eiva reuses only a public pawn delivered by the active Master, leaving snapshots unchanged',
    (tester) async {
      final previous = oculumFightGraphicsEnabled.value;
      oculumFightGraphicsEnabled.value = true;
      addTearDown(() => oculumFightGraphicsEnabled.value = previous);
      final (state, p, _, encounter, group, _, shared) = await openEivaForTest(
        tester,
        true,
      );
      final raw = base64Encode(
        File('assets/fight/eiva_1.webp').readAsBytesSync(),
      );
      expect(raw.length, greaterThan(4096));
      for (final n in [4096, 4097, raw.length]) {
        final projected = p.publicEncounter(<String, dynamic>{
          ...group,
          'tokens': <Map<String, dynamic>>[
            {'id': 'PARTNER', 'name': 'Compagno', 'imageBase64': 'A' * n},
          ],
        });
        final output = (projected['tokens'] as List).single as Map;
        expect((output['imageBase64'] as String).length, n <= 4096 ? n : 0);
      }
      // Establish the authenticated room before opening this viewpoint.
      Navigator.of(tester.element(find.byType(EivaStage))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      const campaign = 'camp';
      shared['campaignId'] = campaign;
      state.realtimeUsers = <Map<String, dynamic>>[
        {
          'userId': 'verified',
          'sessionId': 'sending',
          'campaignId': campaign,
          'role': 'master',
        },
      ];
      state.realtimeInitiativeSession = 'sending';
      state.updateOculumHomeUi(() {});
      state.notifyActiveSheetSummaryChanged();
      await tester.pump();
      final launch = find.byKey(ValueKey('eiva_open_$encounter')).first;
      await tester.ensureVisible(launch);
      await tester.tap(launch);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      final partner = (shared['tokens'] as List).cast<Map>().last;
      partner['imageBase64'] = '';
      final before = jsonEncode(shared);
      ImageProvider? icon() => tester
          .widget<EivaStage>(find.byType(EivaStage))
          .actors
          .firstWhere((a) => a.id == 'PARTNER')
          .portrait;
      expect(icon(), isNull);
      state.decodedImageBase64Cache.decode(raw);
      p.receiveRealtime('sheet_shared', packet(raw)..['campaignId'] = campaign);
      await tester.pump();
      await tester.pump();
      expect(icon(), isA<ResizeImage>());
      expect(
        ((icon()! as ResizeImage).imageProvider as MemoryImage).bytes,
        base64Decode(raw),
      );
      expect(jsonEncode(shared), before);
      for (final key in ['forgottenByBalena', 'monsterBookId']) {
        partner[key] = key == 'forgottenByBalena' ? true : 'il_doppione';
        state.notifyActiveSheetSummaryChanged();
        await tester.pump();
        expect(icon(), isNull);
        partner.remove(key);
      }
      state.realtimeInitiativeSession = 'different';
      state.notifyActiveSheetSummaryChanged();
      await tester.pump();
      expect(icon(), isNull);
      state.realtimeInitiativeSession = 'sending';
      state.notifyActiveSheetSummaryChanged();
      await tester.pump();
      expect(icon(), isNotNull);
      p.receiveRealtime(
        'sheet_shared',
        packet('')
          ..['campaignId'] = campaign
          ..['sentAt'] = '2026-10-25T13:04:00Z',
      );
      await tester.pump();
      await tester.pump();
      expect(icon(), isNull);
      state.realtimeService = null;
      await closeFixture(tester, p);
    },
  );
}
