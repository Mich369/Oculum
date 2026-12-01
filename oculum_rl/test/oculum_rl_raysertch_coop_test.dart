import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void main() {
  test(
    'the authoritative order uses only the sender, real price and one sale',
    () {
      var run = LiteRun(
        seed: 72242,
        biome: LiteBiome.postea,
        hero: LiteHero.evasore,
        weapon: LiteWeapon.arco,
        explorationRoutes: true,
        suspendedRoutes: true,
        playerCount: 2,
      )..obser = 100;
      expect(
        run.addCoopFighter(
          'guest',
          'Ospite',
          LiteHero.evasore,
          LiteWeapon.arco,
        ),
        isTrue,
      );
      var guest = run.coopFighters.single;
      guest.obser = 79;
      run.position = run.reysercthPosition!;
      OculumLiteCoop authority() => OculumLiteCoop(
        runId: 'raysertch',
        localAccount: 'host',
        authority: run,
        send: (_) async => true,
      );
      var session = authority();
      void order(int id, String item, {String transport = 'a'}) =>
          session.receive(
            {
              'runId': 'raysertch',
              'kind': 'playInput',
              'stage': run.stage,
              'arena': run.inputArena,
              'input': id,
              'move': [0, 0],
              'aim': [guest.position.x, guest.position.y],
              'restAction': {
                'id': id,
                'kind': 'reysercth',
                'item': item,
                'actor': 'host',
                'price': 0,
                'position': [20.2, 27],
              },
            },
            account: 'guest',
            sessionId: transport,
            verifiedMaster: false,
          );
      guest.position = const Point(100, 27);
      order(1, 'acceleratore');
      expect(guest.obser, 79);
      guest.position = run.reysercthPosition!;
      order(2, 'propulsore');
      expect(guest.obser, 79);
      order(3, 'acceleratore');
      order(3, 'acceleratore');
      order(4, 'estensore');
      expect(guest.supply.reysercthMod, LiteReysercthMod.acceleratore);
      expect(guest.obser, 19);
      expect(run.obser, 100);
      expect(run.supply.reysercthMod, isNull);
      session.dispose();
      run = LiteRun.fromJson(run.toJson(includeEffects: true));
      guest = run.coopFighters.single;
      session = authority();
      order(1, 'estensore', transport: 'b');
      expect(guest.supply.reysercthMod, LiteReysercthMod.acceleratore);
      expect(guest.obser, 19);
      session.dispose();
    },
  );
}
