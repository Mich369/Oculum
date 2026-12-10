import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void main() {
  for (final decision in [null, false, true]) {
    test(
      'the guest ${decision == true ? 'keeps watching without gameplay input' : 'keeps playing'} '
      'when the new-run vote is $decision',
      () async {
        final world = LiteRun(
          seed: 251,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          playerCount: 2,
        )..addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco);
        final packets = <Map<String, dynamic>>[];
        final guest = OculumLiteCoop(
          runId: 'approved-new-run',
          localAccount: 'guest',
          localSessionId: 'guest-seat',
          send: (packet) async {
            packets.add(packet);
            return true;
          },
        );
        void frame(int id, {bool vote = false}) => guest.receive(
          {
            'kind': 'playState',
            'runId': guest.runId,
            'frame': id,
            'arenaRevision': 0,
            'world': world.toJson(includeEffects: true),
            'acks': <String, Object>{},
            if (vote)
              'newRunVote': {
                'id': 'new-run-vote',
                'stage': world.stage,
                'arena': world.inputArena,
                'remaining': 18,
                'votes': {
                  'master': true,
                  if (decision != null) 'guest': decision,
                },
                if (decision != null) 'decision': decision,
              },
          },
          account: 'master',
          sessionId: 'master-seat',
          verifiedMaster: true,
        );
        frame(1);
        guest
          ..setMovement(const Point(1, 0), walk: false)
          ..fire();
        frame(2, vote: true);
        expect(guest.canAct, decision != true);
        guest.start();
        try {
          await Future<void>.delayed(const Duration(milliseconds: 520));
          final gameplay = packets.where(
            (packet) => packet['kind'] == 'playInput',
          );
          if (decision == true) {
            expect(gameplay, isEmpty);
            expect(
              packets.where((packet) => packet['kind'] == 'playJoin').length,
              greaterThanOrEqualTo(2),
            );
            expect(guest.retryLobbyReady, isFalse);
          } else {
            expect(gameplay, isNotEmpty);
            expect(gameplay.first['attack'], isTrue);
          }
        } finally {
          guest.dispose();
        }
      },
    );
  }

  test(
    'an approved new run keeps an active guest through a slow checkpoint',
    () async {
      final world =
          LiteRun(
              seed: 251,
              hero: LiteHero.evasore,
              weapon: LiteWeapon.arco,
              playerCount: 2,
            )
            ..enemies.clear()
            ..stageClear = true;
      expect(
        world.addCoopFighter(
          'guest',
          'Ospite',
          LiteHero.evasore,
          LiteWeapon.arco,
        ),
        isTrue,
      );
      var publishedFrames = 0;
      late final OculumLiteCoop guest;
      final host = OculumLiteCoop(
        runId: 'slow-checkpoint',
        localAccount: 'master',
        authority: world,
        send: (packet) async {
          if (packet['kind'] == 'playState') publishedFrames++;
          guest.receive(
            packet,
            account: 'master',
            sessionId: 'master-seat',
            verifiedMaster: true,
          );
          return true;
        },
      );
      guest = OculumLiteCoop(
        runId: host.runId,
        localAccount: 'guest',
        localSessionId: 'guest-seat',
        send: (packet) async {
          host.receive(
            packet,
            account: 'guest',
            sessionId: 'guest-seat',
            verifiedMaster: false,
          );
          return true;
        },
      );
      addTearDown(host.dispose);
      addTearDown(guest.dispose);

      Future<void> waitFor(bool Function() ready) async {
        for (var attempt = 0; attempt < 150 && !ready(); attempt++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        expect(ready(), isTrue);
      }

      host.start();
      guest.start();
      await waitFor(() => guest.canAct && world.coopFighters.single.connected);
      host.requestNewRun();
      await waitFor(() => guest.newRunVoteActive);
      guest.voteNewRun(true);
      await waitFor(
        () => host.awaitingNewRunCheckpoint && guest.newRunDecision == true,
      );
      final checkpointTime = world.time;
      // The host expires watchers after four seconds without presence.
      await Future<void>.delayed(const Duration(milliseconds: 4350));
      final seen = publishedFrames;
      await Future<void>.delayed(const Duration(milliseconds: 340));
      expect(
        publishedFrames,
        greaterThan(seen),
        reason: 'host stopped publishing during the checkpoint',
      );
      expect(guest.pausedByHost, isFalse);
      expect(guest.retryLobbyReady, isFalse);
      expect(world.time, checkpointTime);

      host.confirmNewRunCheckpoint();
      await waitFor(() => guest.retryLobbyReady);
    },
  );
}
