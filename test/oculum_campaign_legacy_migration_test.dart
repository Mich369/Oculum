import 'dart:convert';

import 'package:image/image.dart' as img;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

void _art(WidgetTester tester) {
  final bytes = ByteData.sublistView(
    img.encodePng(img.Image(width: 8, height: 8)),
  );
  tester.binding.defaultBinaryMessenger.setMockMessageHandler(
    'flutter/assets',
    (message) async {
      final name = utf8.decode(
        message!.buffer.asUint8List(
          message.offsetInBytes,
          message.lengthInBytes,
        ),
      );
      if (name == 'AssetManifest.bin') {
        return const StandardMessageCodec().encodeMessage(<String, dynamic>{});
      }
      if (const ['.png', '.webp', '.jpg'].any(name.endsWith)) return bytes;
      return null;
    },
  );
}

const _id = 'legacy:one';
const _token = {
  'id': 'archived',
  'sheetTag': 'OLD-NPC',
  'name': 'Sagoma sconosciuta',
  'notes': 'Avviso da conservare',
  'oldFlag': {'state': 'unknown'},
};
const _rows = [
  {'id': 'HERO', 'name': 'Alba', 'sheetTag': 'HERO'},
  _token,
];
Map<String, dynamic> _legacy() => {
  'activeCampaignId': _id,
  'campaignName': 'I passi',
  'multiScheda': true,
  'schedePersonaggio': [
    {'id': 'ALT', 'sheetTag': 'ALT', 'nome': 'Luna'},
    {'id': 'HERO', 'sheetTag': 'HERO', 'nome': 'Alba', 'scudoCritico': '999'},
  ],
  'schedaCorrente': 1,
  'modalitaMaster': true,
  'worldClock': {
    'seconds': 15987,
    'revision': 8,
    'receipts': ['tick-2'],
  },
  'sheetSidebarFolders': [
    {'id': 'f', 'name': 'Viaggio', 'parent': ''},
  ],
  'sheetSidebarPlacements': {
    'HERO': {'folder': 'f', 'order': 0},
  },
  'pawnGuardians': [
    {'id': 'legacy-pawn', 'ownerTag': 'OLD-NPC', 'hp': 7},
  ],
  'pawnDamageReceipts': {
    'damage-4': {'applied': true},
  },
  'pawnPendingDamage': {
    'damage-5': {'amount': 3},
  },
  'masterInitiativePublished': true,
  'masterInitiativeTokens': _rows,
  'masterInitiativeRound': 6,
  'masterInitiativeActiveIndex': 1,
  'masterInitiativeManualOrder': true,
  'masterInitiativeManualCounter': 14,
  'temporaryCombatResistanceEffects': [
    {
      'id': oculumAdaptationResistanceEffectId,
      'ownerSheetId': 'HERO',
      'origin': 'Adattamento',
      'type': 'temporaneo',
      'duration': 'combattimento_corrente',
      'coverage': 'tutti_i_tipi_di_danno',
    },
  ],
  'sessionMaterialByMaster': {
    'local-master': {
      'materials': [
        {'name': 'Ferro', 'difficulty': 9, 'check': 'furbizia'},
      ],
    },
  },
  'storySessionNotes': [
    {'id': 'n', 'text': 'Il passaggio', 'createdAt': '2026-03-08T14:00:00Z'},
  ],
  'masterSessionNotes': 'Note private',
  'ricette': [
    {'id': 'knife', 'nome': 'Coltello'},
  ],
  'mapImageName': 'Passo.png',
  'mapImageDataBase64': 'AQID',
  'mapPlayersCanManageOwnToken': false,
  'mapSplitPanelCount': 2,
  'mapSplitPanels': [
    {'kind': 'sheet', 'sheetTag': 'ALT'},
    {'kind': 'sheet', 'sheetTag': 'HERO'},
  ],
  'localMapTokens': [_token],
  'partyChestCampaigns': {
    _id: {'obser': 18},
    'other': {'obser': 90},
  },
  'monsterBookPartyDiscoveries': {
    '$_id:custom:unknown': {'seen': true},
    'other:beast': {'seen': true},
  },
  'oculumUsername': 'unrelated',
  'campaignDirectoryOwnerId': 'elsewhere',
  'oculumFriends': [
    {'name': 'unrelated'},
  ],
};

void main() {
  testWidgets(
    'MultiScheda keeps clock, folders, pawn receipts, map and a private standalone fight across A → B → A',
    (tester) async {
      _art(tester);
      final (_, p) = await mountFight(tester);
      try {
        final raw = _legacy();
        final before = jsonEncode(raw);
        final migrated = p.migrateLegacyCampaign(raw);
        expect(migrated['worldClock'], raw['worldClock']);
        expect(migrated['masterInitiativePublished'], isFalse);
        expect(migrated['masterInitiativeTokens'], _rows);
        expect(
          migrated['temporaryCombatResistanceEffects'],
          raw['temporaryCombatResistanceEffects'],
        );
        expect(migrated['partyChestCampaigns'], {
          _id: {'obser': 18},
        });
        expect(migrated['monsterBookPartyDiscoveries'].keys, [
          '$_id:custom:unknown',
        ]);
        expect(migrated.keys, isNot(contains('campaignDirectoryOwnerId')));
        expect(jsonEncode(migrated), isNot(contains('unrelated')));
        void check(Map<String, dynamic> saved) {
          expect(saved['id'], _id);
          expect(saved['name'], 'I passi');
          expect(saved['schedaCorrente'], 1);
          expect(saved['schedePersonaggio'], hasLength(2));
          expect(
            saved['schedePersonaggio'][1]['scudoCritico'],
            '$oculumMaxCriticalShields',
          );
          expect(saved['worldClock']['seconds'], 15987);
          expect(saved['worldClock']['receipts'], ['tick-2']);
          for (final key in [
            'sheetSidebarFolders',
            'sheetSidebarPlacements',
            'pawnDamageReceipts',
            'pawnPendingDamage',
            'mapSplitPanels',
          ]) {
            expect(saved[key], raw[key], reason: key);
          }
          expect(saved['pawnGuardians'].single['id'], 'legacy-pawn');
          expect(saved['pawnGuardians'].single['hp'], 7);
          expect(
            saved['sessionMaterialByMaster']['local-master']['materials']
                .first['name'],
            'Ferro',
          );
          expect(saved['masterSessionNotes'], 'Note private');
          expect(saved['storySessionNotes'].single['message'], 'Il passaggio');
          expect(saved['recipes'].single['id'], 'knife');
          expect(saved['mapSplitPanelCount'], 2);
          expect(saved['localMapTokens'].single, _token);
          expect(saved['mapPlayersCanManageOwnToken'], isFalse);
          expect(saved['vttState']['scenes'].single['imageDataBase64'], 'AQID');
          expect(
            saved['masterInitiativeTokens'].last['notes'],
            'Avviso da conservare',
          );
          expect(
            saved['masterInitiativeTokens'].last['oldFlag'],
            _token['oldFlag'],
          );
          expect(saved['masterInitiativeTokens'].last['sheetTag'], 'OLD-NPC');
          expect(saved['masterInitiativeRound'], 6);
          expect(saved['masterInitiativeActiveIndex'], 1);
          expect(saved['masterInitiativeManualCounter'], 14);
          expect(saved['masterInitiativeManualOrder'], isTrue);
          expect(saved['masterInitiativePublished'], isFalse);
          expect(
            saved['masterInitiativeGroups'].first['recoveredUntilPublished'],
            isTrue,
          );
        }

        p.loadCampaign(migrated);
        final snapshot = p.campaignSnapshot();
        check(snapshot);
        p.loadCampaign({
          'id': 'other',
          'schedePersonaggio': [
            {'nome': 'Zeta'},
          ],
        });
        p.loadCampaign(snapshot);
        check(p.campaignSnapshot());
        expect(jsonEncode(raw), before);
        expect(tester.takeException(), isNull);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets(
    'Grouped fights retain explicit zeroes, rewards and unrecognized tokens, ignoring stale publication',
    (tester) async {
      _art(tester);
      final (_, p) = await mountFight(tester);
      try {
        final raw = _legacy()
          ..addAll({
            'selectedMasterInitiativeGroupId': 'g2',
            'masterInitiativeGroups': [
              {
                'id': 'g1',
                'published': true,
                'fightStarted': true,
                'rewards': [
                  {'kind': 'old'},
                ],
              },
              {
                'id': 'g2',
                'tokens': _rows,
                'published': true,
                'round': 0,
                'activeIndex': 0,
                'manualOrder': false,
                'manualCounter': 0,
              },
            ],
            'pendingWingEscapeFalls': {
              'f': {'status': 'record-only'},
            },
          });
        final before = jsonEncode(raw);
        final migrated = p.migrateLegacyCampaign(raw);
        expect(migrated['masterInitiativeGroups'], hasLength(2));
        expect(
          migrated['pendingWingEscapeFalls'],
          raw['pendingWingEscapeFalls'],
        );
        for (final group in migrated['masterInitiativeGroups']) {
          expect(group['recoveredUntilPublished'], isTrue);
          expect(group['published'], isFalse);
        }
        p.loadCampaign(migrated);
        final saved = p.campaignSnapshot();
        expect(saved['selectedMasterInitiativeGroupId'], 'g2');
        expect(saved['masterInitiativeRound'], 0);
        expect(saved['masterInitiativeActiveIndex'], 0);
        expect(saved['masterInitiativeManualOrder'], isFalse);
        expect(saved['masterInitiativeManualCounter'], 0);
        expect(
          saved['masterInitiativeGroups'].first['rewards'].single['kind'],
          'old',
        );
        expect(saved['masterInitiativeTokens'].last['id'], 'archived');
        migrated['masterInitiativeGroups'][0]['rewards'][0]['kind'] = 'changed';
        expect(jsonEncode(raw), before);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets(
    'Only absent fields in a partially grouped fight inherit the old turn order',
    (tester) async {
      _art(tester);
      final (_, p) = await mountFight(tester);
      try {
        final raw = _legacy()
          ..addAll({
            'selectedMasterInitiativeGroupId': 'g',
            'masterInitiativeGroups': [
              {'id': 'g', 'name': 'Primo', 'fightStarted': true},
            ],
          });
        final campaign = p.migrateLegacyCampaign(raw);
        p.loadCampaign(campaign);
        final saved = p.campaignSnapshot();
        expect(saved['masterInitiativeTokens'], hasLength(2));
        expect(saved['masterInitiativeActiveIndex'], 1);
        expect(saved['masterInitiativeRound'], 6);
        expect(saved['masterInitiativeGroups'].first['fightStarted'], isTrue);
        expect(
          saved['temporaryCombatResistanceEffects'],
          raw['temporaryCombatResistanceEffects'],
        );
        raw['masterInitiativeGroups'][0]['tokens'] = [];
        p.loadCampaign(p.migrateLegacyCampaign(raw));
        expect(p.campaignSnapshot()['masterInitiativeTokens'], isEmpty);
        expect(tester.takeException(), isNull);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets(
    'A pre-campaign backup uses its real sheets, preserves explicit new keys and keeps globals outside',
    (tester) async {
      _art(tester);
      final (_, p) = await mountFight(tester);
      try {
        final raw = _legacy()
          ..remove('multiScheda')
          ..addAll({
            'oculumBackup': true,
            'recipes': [],
            'activeCampaignId': '  ',
            'storySessionNotes': [
              {'testo': 'in archivio'},
            ],
            'worldClock': {'ore': 32},
          });
        final migrated = p.migrateLegacyCampaign(raw);
        expect(migrated['schedePersonaggio'], hasLength(2));
        expect(migrated['id'].trim(), isNotEmpty);
        expect(migrated['recipes'], isEmpty);
        expect(migrated['storySessionNotes'], raw['storySessionNotes']);
        expect(migrated['worldClock'], raw['worldClock']);
        expect(jsonEncode(migrated), isNot(contains('unrelated')));
        expect(jsonEncode(migrated), isNot(contains('other:beast')));
        final single = p.migrateLegacyCampaign({
          'nome': 'Unico',
          'sheetTag': 'u',
        });
        expect(single['schedePersonaggio'].single['nome'], 'Unico');
        expect(single['masterInitiativePublished'], isFalse);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  testWidgets(
    'A standalone order with a named slot cannot be replaced by an empty placeholder',
    (tester) async {
      _art(tester);
      final (_, p) = await mountFight(tester);
      try {
        final raw = _legacy()
          ..['selectedMasterInitiativeGroupId'] = 'encounter_2';
        p.loadCampaign(p.migrateLegacyCampaign(raw));
        final saved = p.campaignSnapshot();
        expect(saved['selectedMasterInitiativeGroupId'], 'encounter_2');
        expect(saved['masterInitiativeTokens'], hasLength(2));
        expect(saved['masterInitiativeActiveIndex'], 1);
        expect(
          saved['masterInitiativeGroups'].first['recoveredUntilPublished'],
          isTrue,
        );
        expect(saved['masterInitiativeGroups'].first['fightStarted'], isFalse);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );
}
