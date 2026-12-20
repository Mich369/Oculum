import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_realtime_service.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;
import 'oculum_vtt_controls_test.dart' show openVttMap;

class _Transport extends OculumRealtimeService {
  _Transport(String role)
    : super(
        roomId: 'vtt-test',
        playerName: 'Local',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = role;
  }

  @override
  bool get isConnected => true;

  final scenes = <Map<String, dynamic>>[];
  final chunks = <String>[];
  final moves = <(String, String, String)>[];
  void Function()? afterSnapshot;

  @override
  Future<void> sendVttTokenPatch({
    required String campaignId,
    required String sceneId,
    required String tokenId,
    required String senderRole,
    required String senderTag,
    required double x,
    required double y,
    required double movementUsedMeters,
    bool suppressFx = false,
  }) async {
    moves.add((senderTag, tokenId, campaignId));
  }

  @override
  Future<bool> sendVttSceneSnapshot({
    required Map<String, dynamic> snapshot,
    required String campaignId,
    required String campaignName,
    required String assetId,
    required int assetChunkCount,
    String targetTag = '',
  }) async {
    scenes.add({
      ...snapshot,
      'assetId': assetId,
      'count': assetChunkCount,
      'target': targetTag,
    });
    afterSnapshot?.call();
    return true;
  }

  @override
  Future<bool> sendVttAssetChunk({
    required String assetId,
    required int chunkIndex,
    required int chunkCount,
    required String data,
    String targetTag = '',
  }) async {
    chunks.add(data);
    return true;
  }
}

class _Room {
  _Room(this.probe);
  final OculumPerformanceProbe probe;
  int serial = 0;
  void emit(String event, Map<String, dynamic> data) => probe.receiveRealtime(
    'vtt_$event',
    {'id': 'case-${++serial}', 'senderRole': 'master', ...data},
  );

  void scene({
    String asset = '',
    String campaign = 'host',
    bool view = true,
    bool coView = true,
    bool preserve = false,
    bool closed = false,
  }) => emit('scene_shared', {
    'assetId': asset,
    'assetChunkCount': asset.isEmpty ? 0 : 2,
    'campaignId': campaign,
    'snapshot': {
      'closed': closed,
      'preserveAsset': preserve,
      'campaignId': campaign,
      'permissions': {
        'player': {'view': view},
        'co_master': {'view': coView},
      },
      'scene': {
        'id': 'board',
        'name': 'Riservata',
        'tokens': [
          {'id': 'a', 'name': 'Pedina', 'sheetTag': 'ENEMY', 'x': .1, 'y': .3},
        ],
      },
    },
  });

  void chunk(String asset, int index) => emit('asset_chunk', {
    'assetId': asset,
    'chunkCount': 2,
    'chunkIndex': index,
    'data': index == 0 ? 'AQID' : 'BAUG',
  });

  void move(String campaign, double x) => emit('token_patch', {
    'campaignId': campaign,
    'sceneId': 'board',
    'tokenId': 'a',
    'serverSequence': serial + 1,
    'x': x,
    'y': .3,
  });
}

void main() {
  testWidgets(
    'Master sharing the movement switch preserves the current image',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      final transport = _Transport('master');
      try {
        state.mapMode = 'image';
        state.mapPlayersCanManageOwnToken = true;
        await openVttMap(tester, state);
        final toggle = find.text(
          'I player possono mettere/togliere il proprio token',
        );
        final scroll = find
            .descendant(
              of: find.byKey(state.sheetScrollKey('map') as Key),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(toggle, -180, scrollable: scroll);
        await Scrollable.ensureVisible(tester.element(toggle), alignment: .45);
        await tester.pumpAndSettle();
        state.realtimeService = transport;
        await tester.tap(toggle);
        probe.cancelPendingSave();
        await tester.pump(const Duration(milliseconds: 450));
        final update = transport.scenes.single;
        expect(
          update['scene']['sharedData']['mapPlayersCanManageOwnToken'],
          isFalse,
        );
        expect(update['preserveAsset'], isTrue);
        expect(transport.chunks, isEmpty);
      } finally {
        state.realtimeService = null;
        await closeFixture(tester, probe);
      }
    },
  );

  testWidgets(
    'No image for a closed scene, denied target or mid-send revocation',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      final transport = _Transport('master');
      state.realtimeService = transport;
      try {
        final room = _Room(probe);
        final scene = state.vttState.activeScene as OculumVttScene;
        scene.imageDataBase64 = base64Encode(List.filled(13000, 7));
        Future<void> request() async {
          room.emit('scene_request', {
            'requesterTag': 'Hero',
            'senderRole': 'player',
          });
          await tester.pump();
        }

        scene.visibleToPlayers = false;
        await request();
        expect(transport.scenes.single['closed'], isTrue);
        expect(transport.scenes.single['assetId'], '');
        expect(transport.scenes.single['count'], 0);
        expect(transport.chunks, isEmpty);
        scene.visibleToPlayers = true;
        state.vttState.permissions['player']['view'] = false;
        await request();
        expect(transport.scenes.last['scene'], isNull);
        expect(transport.scenes.last['count'], 0);
        state.realtimeCoMasterTags.add('HERO');
        transport.afterSnapshot = () => scene.visibleToPlayers = false;
        await request();
        expect(transport.scenes.last['count'], 2);
        expect(transport.chunks, isEmpty);
        scene.visibleToPlayers = true;
        transport.afterSnapshot = null;
        await request();
        expect(transport.chunks.join(), scene.imageDataBase64);
        transport.scenes.clear();
        transport.afterSnapshot = () {
          transport.afterSnapshot = null;
          room.emit('scene_request', {
            'requesterTag': 'OTHER',
            'senderRole': 'player',
          });
        };
        await request();
        await tester.pump(const Duration(seconds: 1));
        expect(transport.scenes.map((item) => item['target']), [
          'Hero',
          'OTHER',
        ]);
        expect(transport.scenes.last['count'], 0);
      } finally {
        state.realtimeService = null;
        await closeFixture(tester, probe);
      }
    },
  );

  testWidgets(
    'Only the announced transfer may change progress or survive a refresh',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      state.modalitaMaster = false;
      try {
        final room = _Room(probe);
        room.scene(asset: 'old');
        room.chunk('old', 1);
        room.scene(asset: 'new');
        room.chunk('old', 0);
        room.chunk('unannounced', 0);
        expect(state.realtimeVttAssetAssemblers.keys, ['new']);
        expect(state.realtimeVttAssetProgress, 0);
        room.chunk('new', 1);
        room.scene(preserve: true);
        room.chunk('new', 0);
        expect(
          state.realtimeVisibleVttImageBytes,
          orderedEquals([1, 2, 3, 4, 5, 6]),
        );
        room.chunk('new', 0);
        expect(state.realtimeVttAssetProgress, 1);
        expect(state.realtimeVttAssetAssemblers, isEmpty);
        room.scene(campaign: 'other', preserve: true);
        expect(state.realtimeVisibleVttImageBytes, isNull);
        room.scene(asset: 'partial');
        room.chunk('partial', 0);
        room.scene(closed: true);
        room.chunk('partial', 1);
        expect(state.realtimeVttAssetProgress, 0);
        expect(state.realtimeVttAssetAssemblers, isEmpty);
      } finally {
        await closeFixture(tester, probe);
      }
    },
  );

  testWidgets(
    'Authenticated roles override stale local Master toggles and lose cached data on revocation',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      final transport = _Transport('coMaster');
      state.realtimeService = transport;
      try {
        final room = _Room(probe);
        room.scene(asset: 'live', view: false);
        room.chunk('live', 0);
        room.chunk('live', 1);
        expect(state.realtimeVisibleVttImageBytes, isNotNull);
        room.scene(preserve: true, coView: false);
        expect(state.realtimeVisibleVttScene, isNull);
        expect(state.realtimeVisibleVttImageBytes, isNull);
        expect(state.realtimeVisibleVttSnapshot['scene'], isNull);
        transport.authenticatedRole = 'player';
        state.sonoCoMaster = true;
        room.scene(asset: 'denied', view: false);
        room.chunk('denied', 0);
        expect(state.realtimeVisibleVttScene, isNull);
        expect(state.realtimeVttAssetAssemblers, isEmpty);
        room.scene(view: true, coView: false);
        expect(state.realtimeVisibleVttScene.id, 'board');
        expect(transport.scenes, isEmpty);
      } finally {
        state.realtimeService = null;
        await closeFixture(tester, probe);
      }
    },
  );

  testWidgets(
    'Co-Master uses their own sender tag and a normal player cannot drag a foreign token',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      state.modalitaMaster = false;
      final transport = _Transport('coMaster');
      try {
        final room = _Room(probe);
        room.scene();
        await openVttMap(tester, state);
        state.realtimeService = transport;
        room.scene();
        await tester.pumpAndSettle();
        final pawn = find.byTooltip('Pedina\nTrascina la tua pedina.');
        expect(pawn, findsOneWidget);
        await Scrollable.ensureVisible(tester.element(pawn), alignment: .45);
        await tester.pumpAndSettle();
        expect(pawn.hitTestable(), findsOneWidget);
        await tester.timedDrag(
          pawn,
          const Offset(95, 18),
          const Duration(milliseconds: 220),
        );
        await tester.pump();
        expect(
          state.realtimeVisibleVttScene.tokens.single['x'],
          greaterThan(.1),
        );
        expect(transport.moves, [(probe.ownerTag(), 'a', 'host')]);
        transport.authenticatedRole = 'player';
        room.scene();
        await tester.pumpAndSettle();
        expect(pawn, findsNothing);
        expect(find.byTooltip('Pedina'), findsOneWidget);
      } finally {
        state.realtimeService = null;
        await closeFixture(tester, probe);
      }
    },
  );

  testWidgets(
    'Remote movement follows the shared campaign and never reveals masked monster art',
    (tester) async {
      final (state, probe) = await mountFight(tester);
      state.modalitaMaster = false;
      try {
        final room = _Room(probe);
        final row = <String, dynamic>{
          'id': 'ENEMY',
          'hidden': true,
          'spriteAssetPath':
              'assets/oculum/home_art_authored/theme_orea_gambio_canon_20261202_c_render_f_a8598980.webp',
        };
        state.realtimeVisibleInitiativeSnapshot = <String, dynamic>{
          'tokens': [row],
        };
        room.scene();
        await openVttMap(tester, state);
        final icon = find.descendant(
          of: find.byKey(const ValueKey('vtt-board-canvas')),
          matching: find.byIcon(Icons.open_with),
        );
        room.move('other', .3);
        expect(state.realtimeVisibleVttScene.tokens.single['x'], .1);
        room.move('host', .5);
        expect(state.realtimeVisibleVttScene.tokens.single['x'], .5);
        expect(state.monsterFx, isEmpty);
        row
          ..remove('hidden')
          ..['forgottenByBalena'] = true;
        room.move('host', .6);
        expect(state.monsterFx, isEmpty);
        row.remove('forgottenByBalena');
        room.move('host', .7);
        expect(state.monsterFx, hasLength(1));
        await tester.pump();
        expect(icon, findsOneWidget);
        room.scene(view: false);
        await tester.pump();
        expect(state.monsterFx, isEmpty);
        expect(icon, findsNothing);
      } finally {
        await closeFixture(tester, probe);
      }
    },
  );
}
