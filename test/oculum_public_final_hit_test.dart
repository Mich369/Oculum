import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show StandardMessageCodec;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:oculum/services/oculum_realtime_service.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

class _Room extends OculumRealtimeService {
  _Room()
    : super(
        roomId: 'private-test',
        playerName: 'Master',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = 'master';
  }

  @override
  bool get isConnected => true;
}

void main() {
  testWidgets(
    'Only a confirmed public final hit exposes its existing room ID',
    (tester) async {
      // Snapshot-only test. The shared mount helper also paints the home UI.
      final pixel = ByteData.sublistView(
        img.encodePng(img.Image(width: 32, height: 32)),
      );
      tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        'flutter/assets',
        (message) async {
          if (message == null) return null;
          final path = utf8.decode(Uint8List.sublistView(message));
          if (path == 'AssetManifest.bin') {
            return const StandardMessageCodec().encodeMessage(
              <String, Object>{},
            );
          }
          if (RegExp(r'\.(png|jpe?g|webp)$').hasMatch(path)) return pixel;
          return null;
        },
      );
      final (state, probe) = await mountFight(tester);
      final service = _Room();
      state.realtimeService = service;
      final group = state.masterInitiativeGroups.first as Map<String, dynamic>;
      final tokens = (group['tokens'] as List).cast<Map<String, dynamic>>();
      final source = tokens.first;
      final target = tokens[1];
      final killer = probe.ownerTag();
      const id = 'public-final-hit-17';
      const fight = 'fight-2';
      group.addAll({'published': true, 'fightInstanceId': fight});
      source['fightInstanceId'] = fight;
      final hit = <String, dynamic>{
        'attackId': id,
        'fightInstanceId': fight,
        'killerTag': killer,
        'private': 'private-marker-details',
      };
      target.addAll({
        'nameRevealed': true,
        'status': 'dead',
        'fightInstanceId': fight,
        'eyeMemoryFinalHit': hit,
      });
      final receipt = <String, dynamic>{'targetDownedByHit': true, 'hpLost': 9};
      final request = <String, dynamic>{
        'id': id,
        'scope': probe.permissionScope,
        'encounterId': group['id'],
        'sourceTag': killer,
        'targetTag': 'ENEMY',
        'sourceFightInstance': fight,
        'targetFightInstance': fight,
        'attack': 22,
        'sent': true,
        'damageReceipt': receipt,
        'status': 'resolved',
        'outcome': 'full',
      };
      Map<String, dynamic> snapshot() => probe.publicEncounter(group);
      void private() => expect(jsonEncode(snapshot()), isNot(contains(id)));
      private();
      state.onlineCombatRequests[id] = request;
      private();
      request['attackAcknowledged'] = true;
      final shared = snapshot();
      final rows = (shared['tokens'] as List).cast<Map>();
      expect(
        rows.singleWhere((t) => t.containsKey('eivaFinalHitId'))['id'],
        'ENEMY',
      );
      expect(rows[1]['eivaFinalHitId'], id);
      expect(jsonEncode(shared), isNot(contains('private-marker-details')));
      expect(jsonEncode(shared), isNot(contains('eyeMemoryFinalHit')));
      for (final (row, key, value) in [
        (target, 'status', 'downed'),
        (target, 'nameRevealed', false),
        (target, 'hidden', true),
        (source, 'visible', false),
        (source, 'forgottenByBalena', true),
        (source, 'status', 'fled'),
        (hit, 'fightInstanceId', 'old'),
        (hit, 'killerTag', 'OTHER'),
        (request, 'scope', 'other-room'),
        (request, 'encounterId', 'old'),
        (request, 'sourceFightInstance', 'old'),
        (request, 'targetFightInstance', 'old'),
        (request, 'targetTag', 'OTHER'),
        (request, 'status', 'pending'),
        (request, 'outcome', 'avoided'),
        (request, 'suppressFx', true),
        (receipt, 'hpLost', 0),
        (receipt, 'targetDownedByHit', false),
        (group, 'trainingMode', true),
        (group, 'masterOnlyDraft', true),
        (group, 'published', false),
        (group, 'combatEnded', true),
      ]) {
        final previous = row[key];
        row[key] = value;
        expect(jsonEncode(snapshot()), isNot(contains(id)), reason: key);
        if (previous == null) {
          row.remove(key);
        } else {
          row[key] = previous;
        }
      }
      request.remove('attackAcknowledged');
      request['defenseAcknowledged'] = true;
      expect(jsonEncode(snapshot()), contains(id));
      service.authenticatedRole = 'player';
      private();
      state.realtimeService = null;
      private();
      await closeFixture(tester, probe);
    },
  );
}
