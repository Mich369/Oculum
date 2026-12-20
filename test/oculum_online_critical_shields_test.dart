import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_realtime_service.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

class _Room extends OculumRealtimeService {
  _Room()
    : super(
        roomId: 'critici',
        playerName: 'Test',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      );

  @override
  String get channelName => 'oculum_secure_critici';
}

Map<String, dynamic> _crystals(int intact) => {
  'lunarCrystals': {
    for (final (i, id) in oculumLunarCrystalIds.indexed) id: i < intact ? 3 : 0,
  },
};

void main() {
  test('La patch usa i cristalli dopo la fusione e non crea una riserva', () {
    final existing = <String, dynamic>{
      'monsterBookSourceId': 'mostro_lunare_demoniaco',
      'planarRuntime': _crystals(0),
      'scudoCritico': '3',
      'scudo': '429',
      'scudoOculum': '72',
    };
    final linked = oculumRealtimeMergeSheetPatch(existing, {
      'planarRuntime': _crystals(2),
    });
    expect(linked['scudoCritico'], '1');
    expect(existing['scudoCritico'], '3');
    final broken = oculumRealtimeMergeSheetPatch(linked, {
      'planarRuntime': _crystals(0),
    });
    expect(broken['scudoCritico'], '1');
    expect(broken['scudo'], '429');
    expect(broken['scudoOculum'], '72');
    final legacy = {...linked, 'scudoCritico': '18'};
    final recovered = oculumRealtimeMergeSheetPatch(legacy, {
      'planarRuntime': _crystals(0),
    });
    expect(recovered['scudoCritico'], '1');
    expect(legacy['scudoCritico'], '18');
    final simultaneous = oculumRealtimeMergeSheetPatch(linked, {
      'scudoCritico': '2',
      'planarRuntime': _crystals(1),
    });
    expect(simultaneous['scudoCritico'], '2');
    expect(oculumRealtimeMergeSheetPatch({}, {'scudo': '99'}), {'scudo': '99'});
  });

  testWidgets(
    'La modifica dello staff limita la sola riserva critica anche al replay e sulle schede inattive',
    (tester) async {
      final (state, p) = await mountFight(tester);
      final room = _Room();
      state.realtimeService = room;
      state.modalitaMaster = false;
      state.isMasterHost = false;
      state.sonoCoMaster = false;

      bool edit(String tag, int revision, Map<String, dynamic> fields) =>
          p.receiveStaffSheet({
            'senderRole': 'sheetEdit',
            'authenticatedRole': 'master',
            'serverSequence': revision,
            'sheetId': tag,
            'ownerTag': tag,
            'targetTags': [tag],
            'sheet': fields,
          });
      final tag = p.ownerTag();
      final fields = <String, dynamic>{
        'scudoCritico': '73',
        'scudo': '61',
        'scudoOculum': '52',
      };
      expect(edit(tag, 1, fields), isTrue);
      expect(fields['scudoCritico'], '73');
      expect(state.scudoCriticoController.text, '3');
      expect(state.scudoController.text, '61');
      expect(state.scudoOculumController.text, '52');
      expect(state.schedePersonaggio[0]['scudoCritico'], '3');
      expect(edit(tag, 3, {'scudoCritico': '1'}), isTrue);
      // A late packet is still authoritative for the normal shield only.
      final late = {...fields, 'scudo': '46'};
      expect(edit(tag, 2, late), isTrue);
      expect(state.scudoController.text, '46');
      expect(edit(tag, 2, late), isFalse);
      expect(state.scudoCriticoController.text, '1');

      const other = 'LunaOcu:3690TEST';
      final inactive = <String, dynamic>{
        ...p.snapshot(),
        'sheetTag': other,
        'id': other,
        'monsterBookSourceId': 'mostro_lunare',
        'planarRuntime': _crystals(2),
        'scudoCritico': '0',
      }..remove('realtimeOwnerEditFieldSequences');
      state.schedePersonaggio.add(inactive);
      expect(edit(other, 4, {'scudoCritico': '88'}), isTrue);
      expect(state.schedePersonaggio[1]['scudoCritico'], '1');
      expect(edit(other, 5, {'planarRuntime': _crystals(4)}), isTrue);
      expect(edit(other, 6, {'planarRuntime': _crystals(0)}), isTrue);
      expect(state.schedePersonaggio[1]['scudoCritico'], '0');
      expect(state.scudoCriticoController.text, '1');
      // A JSON number may arrive as a double even when it represents a
      // whole charge. The visible editor must agree with the merged sheet.
      expect(edit(tag, 7, {'scudoCritico': 2.0}), isTrue);
      expect(state.scudoCriticoController.text, '2');
      expect(p.criticalShieldTotal(), 2);
      expect(p.snapshot()['scudoCritico'], '2');
      expect(state.scudoController.text, '46');
      expect(state.scudoOculumController.text, '52');
      expect(edit(tag, 8, {'scudoCritico': 3.0}), isTrue);
      expect(state.scudoCriticoController.text, '3');
      expect(p.criticalShieldTotal(), 3);
      state.realtimeService = null;
      await room.dispose();
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Schede complete e assegnazioni vengono filtrate sia in entrata sia in uscita, i token pubblici restano oscurati',
    (tester) async {
      final (state, p) = await mountFight(tester);
      state.modalitaMaster = true;
      state.isMasterHost = true;
      const other = 'AstraOcu:3690TEST';
      final raw = <String, dynamic>{
        'sheetTag': other,
        'id': other,
        'nome': 'Astra',
        'scudoCritico': '21',
        'scudo': '140',
        'scudoOculum': '80',
      };
      expect(
        p.receiveStaffSheet({
          'senderRole': 'player',
          'targetAudience': 'master_coMaster',
          'sheetId': other,
          'ownerTag': other,
          'sheet': raw,
        }),
        isTrue,
      );
      expect(raw['scudoCritico'], '21');
      expect(state.realtimeSharedSheets.single['sheet']['scudoCritico'], '3');
      expect(state.schedePersonaggio.last['scudoCritico'], '3');
      state.schedePersonaggio.last['scudoCritico'] = '18';
      final outgoing = p.assignmentBody(1);
      expect(outgoing['scudoCritico'], '3');
      expect(outgoing['scudo'], '140');
      expect(outgoing['scudoOculum'], '80');
      expect(state.schedePersonaggio.last['scudoCritico'], '18');
      state.isMasterHost = false;
      state.modalitaMaster = false;
      state.sonoCoMaster = false;
      const enemy = 'OmbraOcu:3690TEST';
      p.receiveStaffSheet({
        'senderRole': 'master',
        'targetAudience': 'players_enemy_tokens',
        'sheetId': enemy,
        'ownerTag': enemy,
        'sheet': {'sheetTag': enemy, 'realtimeRestrictedByMaster': true},
      });
      expect(state.realtimeSharedSheets, hasLength(2));
      expect(
        state.realtimeSharedSheets.last['sheet'].containsKey('scudoCritico'),
        isFalse,
      );
      await closeFixture(tester, p);
    },
  );
}
