import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _account = 'ospite';
const _sessionId = 'ospite-1';
const _runId = 'sotterraneo-67';

LiteRun _scene() {
  final run =
      LiteRun(
          seed: 67,
          enableSeed67Map: false,
          hero: LiteHero.evasore,
          weapon: LiteWeapon.arco,
          biome: LiteBiome.dungeon,
          playerCount: 2,
        )
        ..stage = 8
        ..stageClear = true
        ..achievements.add('sala-segreta:8')
        ..enemies.clear()
        ..obstacles.clear()
        ..fauna.clear();
  run.position = run.secretCachePosition - const Point(5, 0);
  expect(
    run.addCoopFighter(_account, 'Ospite', LiteHero.evasore, LiteWeapon.arco),
    isTrue,
  );
  run.coopFighter(_account)!.position = run.secretCachePosition;
  return run;
}

void _order(
  OculumLiteCoop authority,
  LiteRun world,
  int sequence, {
  String account = _account,
  String? actionArena,
  String? packetArena,
}) {
  final altar = world.secretCachePosition;
  authority.receive(
    {
      'runId': _runId,
      'epoch': authority.epoch,
      'kind': 'playInput',
      'stage': world.stage,
      'arena': packetArena ?? world.inputArena,
      'input': sequence,
      'control': sequence,
      'move': [0, 0],
      'aim': [altar.x, altar.y],
      'restAction': {
        'id': sequence,
        'kind': 'challengeBaghest',
        'item': actionArena ?? world.inputArena,
      },
    },
    account: account,
    sessionId: _sessionId,
    verifiedMaster: false,
  );
}

Future<void> _until(bool Function() state) async {
  final timeout = Stopwatch()..start();
  while (!state()) {
    if (timeout.elapsed > const Duration(seconds: 4)) {
      fail('Il frame della sfida non è arrivato');
    }
    await Future<void>.delayed(const Duration(milliseconds: 15));
  }
}

void main() {
  test(
    'l’ordine dell’ospite avvia Baghest da un solo altare e riprende dal checkpoint',
    () {
      final world = _scene();
      final authority = OculumLiteCoop(
        runId: _runId,
        localAccount: 'master',
        authority: world,
        send: (_) async => true,
      );
      addTearDown(authority.dispose);
      expect(world.canChallengeBaghest, isFalse);
      _order(authority, world, 1);
      expect(world.baghestFight, isTrue);
      expect(world.stageClear, isFalse);
      final roster = world.enemies.map((enemy) => enemy.id).toList();
      expect(roster, hasLength(3));
      _order(authority, world, 1);
      _order(authority, world, 2);
      expect(world.enemies.map((enemy) => enemy.id), roster);

      final saved = LiteRun.fromJson(
        jsonDecode(jsonEncode(world.toJson())) as Map<String, dynamic>,
      );
      expect(saved.baghestFight, isTrue);
      expect(
        saved.enemies.where((enemy) => enemy.kind == LiteEnemyKind.baghest),
        hasLength(1),
      );
      expect(saved.achievements, contains('baghest-sfidato'));
    },
  );

  test('il Master valida account, piano, fase e distanza reali', () {
    final world = _scene();
    final authority = OculumLiteCoop(
      runId: _runId,
      localAccount: 'master',
      authority: world,
      send: (_) async => true,
    );
    addTearDown(authority.dispose);
    final guest = world.coopFighter(_account)!;
    final altar = world.secretCachePosition;
    _order(authority, world, 1, account: 'spettatore');
    _order(authority, world, 2, packetArena: '7');
    _order(authority, world, 3, actionArena: '7');
    expect(world.baghestFight, isFalse);

    guest.position = altar - const Point(2, 0);
    _order(authority, world, 4);
    expect(world.baghestFight, isFalse);
    guest.position = altar - const Point(1.2, 0);
    final wall = LiteObstacle(altar.x - .7, altar.y - 1, .2, 2);
    world.obstacles.add(wall);
    _order(authority, world, 5);
    expect(world.baghestFight, isFalse);
    world.obstacles.clear();
    guest.position = altar;
    guest.hp = 0;
    _order(authority, world, 6);
    expect(world.baghestFight, isFalse);
    guest.hp = guest.maxHp;
    world.stageClear = false;
    _order(authority, world, 7);
    expect(world.baghestFight, isFalse);
    world.stageClear = true;
    _order(authority, world, 8);
    expect(world.baghestFight, isTrue);
  });

  test('due controller propongono e ricevono la sfida dell’ospite', () async {
    final world = _scene();
    late final OculumLiteCoop guest;
    final authority = OculumLiteCoop(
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
        authority.receive(
          packet,
          account: _account,
          sessionId: _sessionId,
          verifiedMaster: false,
        );
        return true;
      },
    );
    addTearDown(guest.dispose);
    addTearDown(authority.dispose);
    authority.start();
    guest.start();
    await _until(() => guest.canChallengeBaghest);
    expect(authority.canChallengeBaghest, isFalse);
    expect(guest.challengeBaghest(), isTrue);
    await _until(() => guest.run?.baghestFight == true);
    expect(
      world.enemies.where((enemy) => enemy.kind == LiteEnemyKind.baghest),
      hasLength(1),
    );
    expect(guest.canChallengeBaghest, isFalse);
  });
}
