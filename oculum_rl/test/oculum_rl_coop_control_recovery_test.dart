import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void main() {
  late LiteRun world;
  late OculumLiteCoop master;

  setUp(() {
    world = LiteRun(
      seed: 251,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      playerCount: 2,
    );
    expect(
      world.addCoopFighter(
        'ospite',
        'Ospite',
        LiteHero.evasore,
        LiteWeapon.arco,
      ),
      isTrue,
    );
    master = OculumLiteCoop(
      runId: 'run',
      localAccount: 'master',
      authority: world,
      send: (_) async => true,
    );
  });
  tearDown(() => master.dispose());

  void receive(String seat, Map<String, Object> payload) {
    master.receive(
      {
        'runId': master.runId,
        'stage': world.stage,
        'arena': world.inputArena,
        ...payload,
      },
      account: 'ospite',
      sessionId: seat,
      verifiedMaster: false,
    );
  }

  void input(String seat, int id, List<int> move) {
    receive(seat, {
      'kind': 'playInput',
      'input': id,
      'move': move,
      'aim': [20, 11],
    });
  }

  test(
    'the Master releases held movement when a guest confirms the portal',
    () {
      world
        ..enemies.clear()
        ..stageClear = true
        ..position = world.portalPosition;
      world.coopFighters.single.position = world.portalPosition;
      input('seat', 1, [0, 0]);
      expect(master.nearPortal('ospite'), isTrue);
      master.move = const Point(1, 0);
      master.slowed = true;
      master.confirmPortal(LiteBiome.foresta);
      expect(world.stage, 0);
      receive('seat', {
        'kind': 'playVote',
        'destination': LiteBiome.foresta.name,
      });
      expect(world.stage, 1);
      expect(master.move, const Point<double>(0, 0));
      expect(master.slowed, isFalse);
    },
  );

  test(
    'a new guest session can resume when only the new session sends joins',
    () async {
      master.start();
      world.shopOpen = true;
      input('old', 37, [1, 0]);
      expect(world.coopFighters.single.movement, const Point<double>(1, 0));
      receive('new', {'kind': 'playJoin'});
      input('new', 1, [-1, 0]);
      expect(world.coopFighters.single.movement, const Point<double>(1, 0));

      await Future<void>.delayed(const Duration(milliseconds: 1350));
      expect(world.coopFighters.single.connected, isTrue);
      receive('new', {'kind': 'playJoin'});
      input('new', 2, [-1, 0]);
      expect(world.coopFighters.single.movement, const Point<double>(-1, 0));
      input('old', 38, [1, 0]);
      expect(world.coopFighters.single.movement, const Point<double>(-1, 0));
    },
  );
}
