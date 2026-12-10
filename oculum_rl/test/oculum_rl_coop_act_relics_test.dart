import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _account = 'ospite';
const _runId = 'reliquie-2';

LiteRun _scene() {
  final run =
      LiteRun(
          seed: 41,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          biome: LiteBiome.campo,
          playerCount: 2,
        )
        ..stage = LiteRun.secondActEntranceFloor
        ..realm = LiteRealm.postea
        ..actRoom = 1
        ..stageClear = true
        ..enemies.clear();
  expect(
    run.addCoopFighter(_account, 'Ospite', LiteHero.evasore, LiteWeapon.arco),
    isTrue,
  );
  return run;
}

OculumLiteCoop _master(LiteRun world) {
  final master = OculumLiteCoop(
    runId: _runId,
    localAccount: 'master',
    authority: world,
    send: (_) async => true,
  );
  addTearDown(master.dispose);
  return master;
}

void _order(
  OculumLiteCoop master,
  LiteRun world,
  int number,
  String kind,
  String data,
) {
  master.receive(
    {
      'runId': _runId,
      'epoch': master.epoch,
      'kind': 'playInput',
      'stage': world.stage,
      'arena': world.inputArena,
      'input': number,
      'control': number,
      'move': [0, 0],
      'aim': [0, 0],
      'restAction': {'id': number, 'kind': kind, 'item': data},
    },
    account: _account,
    sessionId: 'ospite-1',
    verifiedMaster: false,
  );
}

void main() {
  test('l’ospite prende una reliquia condivisa per sala fino a tre', () {
    final world = _scene();
    final master = _master(world);
    final firstArena = world.inputArena;
    _order(master, world, 1, 'takeActRelic', '$firstArena/fendente');
    expect(world.actRelics, [LiteActRelic.fendente]);
    expect(world.takeActRelic(LiteActRelic.custodia), isFalse);

    world.actRoom = 2;
    _order(master, world, 2, 'takeActRelic', '$firstArena/custodia');
    expect(world.actRelics, hasLength(1));
    _order(master, world, 3, 'takeActRelic', '${world.inputArena}/iride');
    world.actRoom = 3;
    _order(master, world, 4, 'takeActRelic', '${world.inputArena}/custodia');
    world.actRoom = 4;
    _order(master, world, 5, 'takeActRelic', '${world.inputArena}/fendente');
    expect(world.actRelics, [
      LiteActRelic.fendente,
      LiteActRelic.iride,
      LiteActRelic.custodia,
    ]);
    expect(world.relicDamage, closeTo(.07, 1e-8));
  });

  test(
    'il riordino respinge azioni anteriori anche dopo uno scambio inverso e riconnessione',
    () {
      final world = _scene()
        ..actRelics.addAll([LiteActRelic.iride, LiteActRelic.fendente]);
      final master = _master(world);
      final original = world.actRelicLayout;
      String move(LiteActRelicLayout layout) =>
          '${layout.arena}/${layout.revision}/${layout.items}/0/1';
      _order(master, world, 1, 'moveActRelic', move(original));
      expect(world.actRelics, [LiteActRelic.fendente, LiteActRelic.iride]);
      _order(master, world, 2, 'moveActRelic', move(original));
      expect(world.actRelics, [LiteActRelic.fendente, LiteActRelic.iride]);
      _order(master, world, 3, 'moveActRelic', move(world.actRelicLayout));
      expect(world.actRelicLayout.items, original.items);

      final resumed = LiteRun.fromJson(
        jsonDecode(jsonEncode(world.toJson())) as Map<String, dynamic>,
      );
      expect(resumed.actRelicLayout.revision, original.revision + 2);
      final resumedMaster = _master(resumed);
      _order(resumedMaster, resumed, 1, 'moveActRelic', move(original));
      expect(resumed.actRelicLayout.items, original.items);
      _order(
        resumedMaster,
        resumed,
        2,
        'moveActRelic',
        move(resumed.actRelicLayout),
      );
      expect(resumed.actRelics, [LiteActRelic.fendente, LiteActRelic.iride]);
    },
  );

  test('il controller dell’ospite riceve il nuovo ordine dal Master', () async {
    final world = _scene()..actRelics.add(LiteActRelic.fendente);
    late final OculumLiteCoop guest;
    final master = OculumLiteCoop(
      runId: _runId,
      localAccount: 'master',
      authority: world,
      send: (packet) async {
        guest.receive(
          packet,
          account: 'master',
          sessionId: 'master-1',
          verifiedMaster: true,
        );
        return true;
      },
    );
    guest = OculumLiteCoop(
      runId: _runId,
      localAccount: _account,
      send: (packet) async {
        master.receive(
          packet,
          account: _account,
          sessionId: 'ospite-1',
          verifiedMaster: false,
        );
        return true;
      },
    );
    addTearDown(guest.dispose);
    addTearDown(master.dispose);
    Future<void> until(bool Function() condition) async {
      final timer = Stopwatch()..start();
      while (!condition()) {
        if (timer.elapsed > const Duration(seconds: 4))
          fail('Frame reliquie assente');
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
    }

    master.start();
    guest.start();
    await until(() => guest.canEditActRelics);
    guest.takeActRelic(LiteActRelic.iride, guest.run!.inputArena);
    await until(() => guest.run?.actRelics.length == 2);
    guest.moveActRelic(0, 1, guest.run!.actRelicLayout);
    await until(() => guest.run?.actRelics.first == LiteActRelic.iride);
    expect(world.actRelics, [LiteActRelic.iride, LiteActRelic.fendente]);
  });
}
