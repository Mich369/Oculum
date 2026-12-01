import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _scene() {
  final run = LiteRun(
    seed: 104,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    playerCount: 3,
  )..stageClear = true;
  for (final account in ['buyer', 'peer']) {
    expect(
      run.addCoopFighter(account, account, LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
  }
  final frame = run.toJson()
    ..['eyeSymbols'] = 4
    ..['secretRelics'] = {
      '': ['stillnessRing', 'clownHammer'],
      'buyer': ['stillnessRing', 'clownHammer'],
      'peer': ['stillnessRing', 'clownHammer'],
    };
  for (final fighter in frame['fighters'] as List) {
    fighter['eyeSymbols'] = 4;
  }
  return LiteRun.fromJson(frame);
}

void main() {
  test('authority spends for the authenticated sender and ignores replays', () {
    var run = _scene();
    OculumLiteCoop authority() => OculumLiteCoop(
      runId: 'eyes',
      localAccount: 'master',
      authority: run,
      send: (_) async => true,
    );
    var master = authority();

    void order(
      String sender,
      String session,
      String item, {
      required int sequence,
      int action = 1,
    }) {
      master.receive(
        {
          'runId': 'eyes',
          'kind': 'playInput',
          'stage': run.stage,
          'arena': run.inputArena,
          'input': sequence,
          'move': [0, 0],
          'aim': [13, 11],
          'restAction': {
            'id': action,
            'kind': 'eyeRelic',
            'item': item,
            'fighter': 'peer',
            'cost': 0,
          },
        },
        account: sender,
        sessionId: session,
        verifiedMaster: false,
      );
    }

    order('unknown', 'outsider', 'stillnessRing', sequence: 1);
    order('buyer', 'a', 'unknownItem', sequence: 1);
    expect(run.eyeSymbolsOf(run.coopFighter('buyer')), 4);
    order('buyer', 'a', 'stillnessRing', sequence: 2, action: 2);
    expect(run.eyeSymbolsOf(run.coopFighter('buyer')), 3);
    expect(run.eyeSymbolsOf(run.coopFighter('peer')), 4);
    expect(run.eyeSymbolsOf(), 4);
    order('buyer', 'a', 'stillnessRing', sequence: 3, action: 3);
    expect(run.eyeSymbolsOf(run.coopFighter('buyer')), 3);
    master.dispose();

    run = LiteRun.fromJson(
      jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
          as Map<String, dynamic>,
    );
    master = authority();
    order('buyer', 'b', 'stillnessRing', sequence: 1);
    expect(run.eyeSymbolsOf(run.coopFighter('buyer')), 3);
    order('buyer', 'b', 'clownHammer', sequence: 2, action: 2);
    expect(run.eyeSymbolsOf(run.coopFighter('buyer')), 1);
    expect(run.eyeSymbolsOf(run.coopFighter('peer')), 4);
    expect(run.eyeSymbolsOf(), 4);

    final client = OculumLiteCoop(
      runId: 'eyes',
      localAccount: 'buyer',
      send: (_) async => true,
    );
    client.receive(
      {
        'runId': 'eyes',
        'kind': 'playState',
        'world': run.toJson(includeEffects: true),
        'frame': 1,
      },
      account: 'master',
      sessionId: 'master-session',
      verifiedMaster: true,
    );
    expect(client.run!.eyeSymbolsOf(client.localFighter), 1);
    expect(
      client.run!.eyeRelicUpgraded(
        LiteEyeRelicUpgrade.clownHammer,
        client.localFighter,
      ),
      isTrue,
    );
    client.dispose();
    master.dispose();
  });
}
