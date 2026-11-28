import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _epoch = 3;

class _Party {
  _Party(int count)
    : world = LiteRun(
        seed: 111,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        difficulty: LiteDifficulty.difficile,
        playerCount: count,
      ) {
    world
      ..enemies.clear()
      ..stageClear = true
      ..obstacles.clear();
    for (var index = 1; index < count; index++) {
      expect(
        world.addCoopFighter(
          'guest-$index',
          'Ospite $index',
          LiteHero.ashley,
          LiteWeapon.arco,
        ),
        isTrue,
      );
    }
    host = OculumLiteCoop(
      runId: 'current-run',
      localAccount: 'host',
      authority: world,
      epoch: _epoch,
      send: (packet) async {
        if (packet['kind'] == 'playState') frames.add(packet);
        return true;
      },
    );
    addTearDown(host.dispose);
    host.start();
    receive({'kind': 'playJoin'});
  }

  final LiteRun world;
  late final OculumLiteCoop host;
  final frames = <Map<String, dynamic>>[];

  void receive(Map<String, dynamic> packet, {String account = 'guest-1'}) {
    host.receive(
      {'runId': host.runId, 'epoch': _epoch, ...packet},
      account: account,
      sessionId: 'seat-$account',
      verifiedMaster: false,
    );
  }

  Map<String, dynamic> scope(Map<String, dynamic> frame) => {
    'kind': 'playVote',
    'stage': world.stage,
    'arena': world.inputArena,
    'newRunArenaRevision': frame['newRunArenaRevision'] ?? 0,
  };

  void ballot(
    Map<String, dynamic> frame,
    bool agree, {
    String account = 'guest-1',
    Map<String, dynamic> overrides = const {},
  }) => receive({
    ...scope(frame),
    'newRunBallot': (frame['newRunVote'] as Map)['id'],
    'newRunChoice': agree,
    ...overrides,
  }, account: account);

  Future<Map<String, dynamic>> frameWhere(
    bool Function(Map<String, dynamic>) predicate,
  ) async {
    final stop = DateTime.now().add(const Duration(seconds: 4));
    while (DateTime.now().isBefore(stop)) {
      for (final frame in frames.reversed) {
        if (predicate(frame)) return frame;
      }
      await Future<void>.delayed(const Duration(milliseconds: 12));
    }
    throw StateError('Expected authoritative vote frame did not arrive');
  }

  Future<Map<String, dynamic>> get open => frameWhere(
    (frame) =>
        frame['newRunVote'] is Map &&
        (frame['newRunVote'] as Map)['decision'] == null,
  );
}

void _replicate(OculumLiteCoop guest, Map<String, dynamic> frame) {
  guest.receive(
    frame,
    account: 'host',
    sessionId: 'master-seat',
    verifiedMaster: true,
  );
}

void main() {
  test(
    'a guest may propose and everyone returns only after the checkpoint',
    () async {
      final party = _Party(3);
      final host = party.host;
      final world = party.world;
      final guest = OculumLiteCoop(
        runId: host.runId,
        localAccount: 'guest-1',
        epoch: _epoch,
        send: (packet) async {
          party.receive(packet);
          return true;
        },
      );
      addTearDown(guest.dispose);
      _replicate(
        guest,
        await party.frameWhere((frame) => frame['newRunVote'] == null),
      );
      expect(guest.canRequestNewRun, isTrue);
      guest.requestNewRun();
      final active = await party.open;
      _replicate(guest, active);
      expect(guest.newRunVoteActive, isTrue);
      expect(guest.newRunVoters, 3);
      expect(guest.newRunSecondsRemaining, inInclusiveRange(1, 18));
      expect(guest.localNewRunChoice, isTrue);
      expect(host.newRunYes, 1);
      expect(world.finished, isFalse);
      expect(host.canAct, isTrue);
      final before = world.time;
      await Future<void>.delayed(const Duration(milliseconds: 55));
      expect(world.time, greaterThan(before));

      party.ballot(active, false, account: 'guest-1');
      party.ballot(
        active,
        false,
        account: 'guest-2',
        overrides: {'epoch': _epoch - 1},
      );
      party.ballot(
        active,
        false,
        account: 'guest-2',
        overrides: {'arena': 'other'},
      );
      expect(host.newRunNo, 0);
      expect(host.newRunYes, 1);
      host.voteNewRun(true);
      party.ballot(active, false, account: 'guest-2');
      expect(host.newRunDecision, isTrue);
      expect(host.awaitingNewRunCheckpoint, isTrue);
      expect(host.retryLobbyReady, isFalse);
      expect(host.canAct, isFalse);
      final waiting = await party.frameWhere(
        (frame) => (frame['newRunVote'] as Map?)?['decision'] == true,
      );
      _replicate(guest, waiting);
      expect(guest.retryLobbyReady, isFalse);
      final savedAt = world.time;
      await Future<void>.delayed(const Duration(milliseconds: 55));
      expect(world.time, savedAt);
      expect(world.coopFighters, hasLength(2));

      host.confirmNewRunCheckpoint();
      final ready = await party.frameWhere(
        (frame) => (frame['newRunVote'] as Map?)?['checkpointSaved'] == true,
      );
      _replicate(guest, ready);
      expect(guest.retryLobbyReady, isTrue);
      _replicate(guest, waiting);
      expect(guest.retryLobbyReady, isTrue);
      expect(world.finished, isFalse);
    },
  );

  test(
    'a no majority preserves the run and obsolete ballots cannot vote again',
    () async {
      final party = _Party(3);
      final host = party.host;
      host.requestNewRun();
      final first = await party.open;
      party.ballot(first, false);
      party.ballot(first, false, account: 'guest-2');
      expect(host.newRunDecision, isFalse);
      expect(host.canRequestNewRun, isTrue);
      expect(host.retryLobbyReady, isFalse);
      expect(party.world.finished, isFalse);
      expect(host.canAct, isTrue);

      final firstId = (first['newRunVote'] as Map)['id'];
      host.requestNewRun();
      final second = await party.frameWhere((frame) {
        final vote = frame['newRunVote'];
        return vote is Map && vote['id'] != firstId && vote['decision'] == null;
      });
      party.ballot(first, false);
      expect(host.newRunNo, 0);
      party.ballot(second, true);
      party.ballot(second, false, account: 'guest-2');
      expect(host.newRunDecision, isTrue);
    },
  );

  test(
    'the host resolves a tie just once and stale arena votes are ignored',
    () async {
      final party = _Party(2);
      final host = party.host;
      host.requestNewRun();
      final first = await party.open;
      party.world.stage++;
      final departed = await party.frameWhere(
        (frame) =>
            frame['newRunArenaRevision'] == 1 && frame['newRunVote'] == null,
      );
      expect(host.newRunVoteActive, isFalse);
      party.world.stage--;
      await party.frameWhere((frame) => frame['newRunArenaRevision'] == 2);
      party.receive({
        ...party.scope(first),
        'newRunPropose': true,
        'newRunArenaRevision': departed['newRunArenaRevision'],
      });
      expect(host.newRunVoteActive, isFalse);

      host.requestNewRun();
      final active = await party.frameWhere(
        (frame) =>
            frame['newRunArenaRevision'] == 2 &&
            (frame['newRunVote'] as Map?)?['decision'] == null &&
            frame['newRunVote'] != null,
      );
      party.ballot(active, false);
      expect(host.newRunVoteTied, isTrue);
      final result = host.newRunDecision;
      expect(result, isA<bool>());
      party.ballot(active, true);
      expect(host.newRunDecision, result);
      expect(host.newRunNo, 1);
    },
  );

  test('a pending vote leaves the party alive with a token to spend', () async {
    final party = _Party(2);
    party.host.requestNewRun();
    await party.open;
    final guest = party.world.coopFighter('guest-1')!;
    final world = party.world.toJson();
    final restored = LiteRun.fromJson({
      ...world,
      'hp': 0,
      'supplies': {'token': true},
      'fighters': [
        for (final entry in world['fighters'] as List)
          {...entry as Map, 'hp': 0},
      ],
      'downedCoop': {'0': 0.2, '${guest.id}': 1.0},
    });
    party.host.stop();
    final session = OculumLiteCoop(
      runId: 'pending-token',
      localAccount: 'host',
      epoch: _epoch,
      authority: restored,
      send: (_) async => true,
    );
    addTearDown(session.dispose);
    session.requestNewRun();
    expect(session.newRunVoteActive, isTrue);
    expect(restored.hostDown, isTrue);
    restored.step(.1);
    expect(restored.finished, isFalse);
    expect(restored.supply.token, isTrue);
    restored.step(.12);
    expect(restored.hp, greaterThan(0));
    expect(restored.supply.token, isFalse);
    expect(restored.finished, isFalse);
    expect(session.newRunVoteActive, isTrue);
  });
}
