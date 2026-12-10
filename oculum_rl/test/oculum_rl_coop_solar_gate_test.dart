import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _runId = 'solare-32';
const _account = 'ospite';
const _guestId = 'ospite-1';
const _stairs = Point<double>(17, 3.1);

LiteRun _scene() {
  final run =
      LiteRun(
          seed: 32,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          biome: LiteBiome.campo,
          playerCount: 2,
        )
        ..stage = 4
        ..stageClear = true
        ..solarStairs = _stairs
        ..enemies.clear()
        ..obstacles.clear();
  expect(
    run.addCoopFighter(_account, 'Ospite', LiteHero.evasore, LiteWeapon.arco),
    isTrue,
  );
  run.coopFighter(_account)!.position = _stairs;
  return run;
}

void _sendOrder(
  OculumLiteCoop authority,
  LiteRun world,
  int number, {
  String? arena,
}) {
  authority.receive(
    {
      'runId': _runId,
      'epoch': authority.epoch,
      'kind': 'playInput',
      'stage': world.stage,
      'arena': world.inputArena,
      'input': number,
      'control': number,
      'move': [0, 0],
      'aim': [_stairs.x, _stairs.y],
      'restAction': {
        'id': number,
        'kind': 'solarInteraction',
        'item': arena ?? world.inputArena,
      },
    },
    account: _account,
    sessionId: _guestId,
    verifiedMaster: false,
  );
}

Future<void> _until(bool Function() condition) async {
  final timeout = Stopwatch()..start();
  while (!condition()) {
    if (timeout.elapsed > const Duration(seconds: 4))
      fail('Frame solare assente');
    await Future<void>.delayed(const Duration(milliseconds: 15));
  }
}

void main() {
  test('l’ospite raggiunge le scale e il Master apre il Dungeon Solare', () {
    final world = _scene();
    final master = OculumLiteCoop(
      runId: _runId,
      localAccount: 'master',
      authority: world,
      send: (_) async => true,
    );
    addTearDown(master.dispose);
    expect(world.canEnterSolarDungeon, isFalse);

    final guest = world.coopFighter(_account)!;
    guest.position += const Point(2, 0);
    _sendOrder(master, world, 1);
    expect(world.inSolarDungeon, isFalse);
    guest.position = _stairs;
    _sendOrder(master, world, 2, arena: '3');
    expect(world.inSolarDungeon, isFalse);
    _sendOrder(master, world, 3);
    expect(world.solarPhase, LiteSolarPhase.courtyard);
    final roster = world.enemies.map((enemy) => enemy.id).toList();
    _sendOrder(master, world, 4, arena: '4');
    expect(world.enemies.map((enemy) => enemy.id), roster);
  });

  test(
    'due controller attraversano le scale e l’ospite avvia il Guardiano',
    () async {
      final world = _scene();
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
            sessionId: _guestId,
            verifiedMaster: false,
          );
          return true;
        },
      );
      addTearDown(guest.dispose);
      addTearDown(master.dispose);
      master.start();
      guest.start();
      await _until(() => guest.canEnterSolarDungeon);
      expect(master.canEnterSolarDungeon, isFalse);
      expect(guest.solarInteraction(), isTrue);
      await _until(() => guest.run?.solarPhase == LiteSolarPhase.courtyard);
      world.enemies.clear();
      await _until(() => world.solarPhase == LiteSolarPhase.guard);
      world.enemies.clear();
      await _until(() => world.solarBossWaiting);
      world.coopFighter(_account)!.position = world.portalPosition;
      await _until(() => guest.canEnterSolarBoss);
      expect(master.canEnterSolarBoss, isFalse);
      expect(guest.solarInteraction(), isTrue);
      await _until(() => guest.run?.solarPhase == LiteSolarPhase.boss);
      expect(
        world.enemies.where(
          (enemy) => enemy.kind == LiteEnemyKind.guardianoSolare,
        ),
        hasLength(1),
      );
      expect(guest.canEnterSolarBoss, isFalse);

      final saved = LiteRun.fromJson(
        jsonDecode(jsonEncode(world.toJson())) as Map<String, dynamic>,
      );
      expect(saved.solarPhase, LiteSolarPhase.boss);
      expect(
        saved.enemies.where(
          (enemy) => enemy.kind == LiteEnemyKind.guardianoSolare,
        ),
        hasLength(1),
      );
    },
  );
}
