import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

String _account(int seat) =>
    '02030405-9999-9999-9999-${seat.toString().padLeft(12, '0')}';
String _session(int seat) => 'rl-desktop-20261202-${_account(seat)}';

Future<Map<String, dynamic>> _capture(
  LiteRun world, {
  bool shortOrigins = false,
}) async {
  const runId = 'c2dc025b-9b26-49e1-80ce-b100b7535649';
  final ready = Completer<Map<String, dynamic>>();
  final host = OculumLiteCoop(
    runId: runId,
    localAccount: _account(0),
    localSessionId: _session(0),
    authority: world,
    epoch: 123,
    send: (packet) async {
      if (packet['kind'] == 'playState' && !ready.isCompleted) {
        ready.complete(packet);
      }
      return true;
    },
  );
  try {
    host.start();
    for (var seat = 1; seat <= 5; seat++) {
      host.receive(
        {
          'runId': runId,
          'epoch': 123,
          'kind': 'playInput',
          'stage': world.stage,
          'arena': world.inputArena,
          'input': 3411 + seat,
          'control': 3711 + seat,
          'move': [0, 0],
          'aim': [40, 27],
          if (shortOrigins) 'shortProjectileOrigins': true,
        },
        account: _account(seat),
        sessionId: _session(seat),
        verifiedMaster: false,
      );
    }
    host.receive(
      {
        'runId': runId,
        'epoch': 123,
        'kind': 'playJoin',
        if (shortOrigins) 'shortProjectileOrigins': true,
      },
      account: _account(1),
      sessionId: _session(1),
      verifiedMaster: false,
    );
    final packet = await ready.future.timeout(const Duration(seconds: 3));
    expect(packet['acks'], hasLength(5));
    expect(packet['controlAcks'], hasLength(5));
    return packet;
  } finally {
    host.dispose();
  }
}

LiteRun _atAerovyr() {
  final initial = LiteRun(
    seed: 251,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    difficulty: LiteDifficulty.difficile,
    playerCount: 6,
    explorationRoutes: true,
    suspendedRoutes: true,
  );
  const party = [
    LiteHero.ashley,
    LiteHero.cavaliereLunare,
    LiteHero.scostubandito,
    LiteHero.granScostumato,
    LiteHero.lusierTre,
  ];
  for (var seat = 1; seat <= 5; seat++) {
    expect(
      initial.addCoopFighter(
        _account(seat),
        'Giocatore $seat',
        party[seat - 1],
        LiteWeapon.values[seat],
      ),
      isTrue,
    );
  }
  final frame = initial.toJson()
    ..['stage'] = LiteRun.finalStage
    ..['stageClear'] = true
    ..['victorious'] = true
    ..['achievements'] = ['campagna-completata'];
  final world = LiteRun.fromJson(frame);
  expect(world.enterThirdAct(), isTrue);
  while (world.thirdRoom < LiteThirdAct.rooms.length) {
    world.stageClear = true;
    expect(world.advanceThirdAct(remote: true), isTrue);
  }
  expect(
    world.enemies.any((enemy) => enemy.kind == LiteEnemyKind.aerovyr),
    isTrue,
  );
  world.level = 21;
  world.exp = 32000;
  for (final (index, fighter) in world.coopFighters.indexed) {
    fighter.experience = 32000;
    fighter.position = world.position;
    fighter.obser = 130 + index * 260;
  }
  return world;
}

void _populate(LiteRun world, int projectiles) {
  // 48 shots is eight overlapping attacks/projectiles per actor, including
  // enemy casts. The probe repeats with a more crowded synthetic 96 shots.
  for (var index = 0; index < projectiles; index++) {
    final caster = world.coopFighters[index % world.coopFighters.length];
    final angle = index * .596347;
    world.projectiles.add(
      LiteProjectile(
        position: world.position + Point(1.33 + index / 32, .21 + index / 71),
        direction: Point(cos(angle), sin(angle)),
        speed: 9.5,
        remaining: 5.4 - (index % 9) * .19,
        damage: 12.5 + index % 12,
        fromEnemy: index % 4 == 0,
        magic: index.isOdd,
        sourceCloneId: index % 4 == 0 ? null : caster.id,
      ),
    );
  }
}

void _seedPossessions(LiteRun world) {
  for (final (index, actor) in [null, ...world.coopFighters].indexed) {
    final weapons = LiteWeapon.values
        .where(
          (w) =>
              w != (actor?.weapon ?? world.weapon) &&
              w != LiteWeapon.fucileScostubandito &&
              w != LiteWeapon.armamentoNaturale &&
              w != (actor?.hero ?? world.hero).fixedWeapon,
        )
        .skip(index + 2)
        .take(4);
    if (actor == null) {
      world.ownedWeapons.addAll(weapons);
    } else {
      actor.ownedWeapons.addAll(weapons);
    }
    for (final scroll in LiteScroll.values.take(6)) {
      if (actor == null) {
        world.scrolls[scroll.index] = 8;
      } else {
        actor.supply.scrolls[scroll] = 8;
      }
    }
  }
}

void _dropInventory(LiteRun world) {
  for (var i = 0; i < 16; i++) {
    final actor = i % 6 == 0 ? null : world.coopFighters[(i % 6) - 1];
    final grid = world.inventoryGrid(actor);
    final eligible = grid.entries.where(
      (entry) => grid.droppableIds.contains(entry.item.id),
    );
    final weapon = eligible
        .where((entry) => entry.item.kind == LiteInventoryKind.weapon)
        .firstOrNull;
    final selected = i < 8 && weapon != null
        ? weapon
        : eligible.firstWhere(
            (entry) => entry.item.kind == LiteInventoryKind.scroll,
          );
    expect(world.dropInventoryItem(selected.item.id, actor), isTrue);
  }
}

void main() {
  test(
    'six-player Aerovyr packets with 16 ground items fit the live budget',
    () async {
      for (final shots in [0, 48, 96, 107, 110, 170]) {
        final world = _atAerovyr();
        _seedPossessions(world);
        _populate(world, shots);
        _dropInventory(world);
        final shortOrigins = shots == 170;
        final packet = await _capture(world, shortOrigins: shortOrigins);
        final bodyKey = shortOrigins ? 'worldWithShortOrigins' : 'world';
        final wireWorld = packet[bodyKey] as Map<String, dynamic>;
        final savedProjectiles = world.toJson()['projectiles'];
        expect(wireWorld['fighters'], hasLength(5));
        expect(wireWorld['projectiles'], hasLength(shots));
        final replica = LiteRun.fromJson(
          jsonDecode(jsonEncode(wireWorld)) as Map<String, dynamic>,
        );
        expect(replica.inventoryDrops, hasLength(16));
        expect(replica.toJson()['projectiles'], savedProjectiles);

        // The SQL limit measures jsonb::text. Include whitespace and reserve
        // a margin for numeric expansion and other serializer differences.
        final bytes = utf8
            .encode(const JsonEncoder.withIndent('').convert(packet))
            .length;
        expect(bytes, lessThan(48 * 1024 - 1024), reason: '$shots projectiles');
        if (shortOrigins) {
          expect(packet['world'], isNull);
          final legacy = await _capture(world);
          expect(legacy['worldWithShortOrigins'], isNull);
          expect(
            utf8
                .encode(const JsonEncoder.withIndent('').convert(legacy))
                .length,
            greaterThan(48 * 1024),
          );
        }
        if (shots == 110) {
          final full = {
            ...packet,
            'world': {...wireWorld, 'projectiles': savedProjectiles},
          };
          final fullBytes = utf8
              .encode(const JsonEncoder.withIndent('').convert(full))
              .length;
          expect(fullBytes, greaterThan(48 * 1024));
        }
      }
    },
  );

  test('six-player reinforced waves fit both negotiated frame formats', () async {
    final world = LiteRun(
      seed: 251,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
      difficulty: LiteDifficulty.medio,
      playerCount: 6,
      biome: LiteBiome.campo,
      explorationRoutes: true,
      suspendedRoutes: true,
      compassChambers: true,
      canonicalEncounters: true,
      cyclicFloorEncounters: true,
      coopOpeningLifeBalance: true,
      coopOpeningQuantityBalance: true,
      coopOpeningDamageBalance: true,
    );
    for (var seat = 1; seat <= 5; seat++) {
      expect(
        world.addCoopFighter(
          _account(seat),
          'Giocatore $seat',
          LiteHero.evasore,
          LiteWeapon.values[seat],
        ),
        isTrue,
      );
    }
    world
      ..stage = 8
      ..stageClear = true
      ..position = world.portalPosition;
    expect(world.advanceCoop(LiteBiome.campo), isTrue);
    expect(world.arenaTrial, isNull);
    expect(world.quests.first.target, 16);
    _seedPossessions(world);
    _populate(world, 96);
    _dropInventory(world);

    for (final shortOrigins in [false, true]) {
      final packet = await _capture(world, shortOrigins: shortOrigins);
      final key = shortOrigins ? 'worldWithShortOrigins' : 'world';
      final wireWorld = packet[key] as Map<String, dynamic>;
      final replica = LiteRun.fromJson(
        jsonDecode(jsonEncode(wireWorld)) as Map<String, dynamic>,
        fromCoopFrame: true,
      );
      expect(replica.quests.first.target, 16);
      expect(replica.inventoryDrops, hasLength(16));
      expect(replica.projectiles, hasLength(96));
      expect(replica.coopFighters, hasLength(5));
      expect(
        replica.enemies.map((foe) => (foe.id, foe.position, foe.hp)),
        world.enemies.map((foe) => (foe.id, foe.position, foe.hp)),
      );
      final bytes = utf8
          .encode(const JsonEncoder.withIndent('').convert(packet))
          .length;
      expect(
        bytes,
        lessThan(48 * 1024 - 1024),
        reason:
            'Opening wave packet of $bytes bytes with shortOrigins=$shortOrigins',
      );
    }
  });

  test('wire compaction preserves defaults, values and legacy save format', () {
    final world = LiteRun(
      seed: 251,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.arco,
    );
    world.projectiles.addAll([
      LiteProjectile(
        position: const Point(8, 11),
        origin: const Point(4, 10),
        direction: const Point(1, 0),
        speed: 9,
        remaining: 5,
        damage: 2,
      ),
      LiteProjectile(
          position: const Point(9, 12),
          origin: const Point(6, 8),
          direction: const Point(0, -1),
          speed: 8,
          remaining: 4,
          damage: 3,
          fromEnemy: true,
          magic: true,
          boomerang: true,
          returning: true,
          ownerCanHeal: false,
          nonLethal: true,
          ignites: true,
          carriesChill: true,
          kind: LiteProjectileKind.looseRock,
          loosePropKind: LiteLoosePropKind.values.last,
          sourceCloneId: 123,
          bounces: 2,
        )
        ..age = 2.125
        ..hit.addAll([22, 47]),
      LiteProjectile(
        position: const Point(4, 5),
        direction: const Point(1, 0),
        speed: 7,
        remaining: 3,
        damage: 1,
      )..age = -0.0,
      LiteProjectile(
        position: const Point(0.0, 5),
        origin: const Point(-0.0, 5),
        direction: const Point(1, 0),
        speed: 7,
        remaining: 3,
        damage: 1,
      ),
    ]);
    final saved = world.toJson();
    final wire = world.toJson(includeEffects: true);
    final shortWire = world.toJson(
      includeEffects: true,
      shortProjectileOrigins: true,
    );
    expect(world.toJson(shortProjectileOrigins: true), saved);
    final regularShots = saved['projectiles'] as List;
    final wireShots = wire['projectiles'] as List;
    final shortShots = shortWire['projectiles'] as List;
    expect(shortShots[0]['o'], wireShots[0]['origin']);
    expect(shortShots[0].containsKey('origin'), isFalse);
    expect(shortShots[1]['o'], wireShots[1]['origin']);
    expect(shortShots[2]['o'], isTrue);
    expect((shortShots[3]['o'] as List).first.isNegative, isTrue);
    const defaults = {
      'age': .0,
      'fromEnemy': false,
      'magic': false,
      'boomerang': false,
      'returning': false,
      'ownerCanHeal': true,
      'nonLethal': false,
      'banditCapture': false,
      'hit': <int>[],
    };
    for (final field in defaults.entries) {
      expect(regularShots.first[field.key], field.value);
      expect(
        wireShots.first.containsKey(field.key),
        isFalse,
        reason: field.key,
      );
    }
    // Capture is false for this non-lethal rock. A full checkpoint writes
    // the explicit value; both realtime formats omit this default.
    final compactRock = Map<String, dynamic>.of(
      regularShots[1] as Map<String, dynamic>,
    );
    expect(compactRock.remove('banditCapture'), isFalse);
    expect(wireShots[1], compactRock);
    expect(shortShots[1].containsKey('banditCapture'), isFalse);
    expect(wireShots[2]['age'].isNegative, isTrue);
    for (final frame in [saved, wire, shortWire]) {
      final restored = LiteRun.fromJson(
        jsonDecode(jsonEncode(frame)) as Map<String, dynamic>,
      );
      expect(restored.toJson()['projectiles'], regularShots);
      expect(restored.projectiles[2].age.isNegative, isTrue);
      expect(restored.projectiles.last.origin.x.isNegative, isTrue);
    }
  });

  test('late legacy spectators select fallback until their session expires', () async {
    const runId = 'mixed-test';
    const authorityAccount = 'master';
    const authoritySession = 'master-device';
    final world = _atAerovyr();
    _populate(world, 1);
    final packets = <Map<String, dynamic>>[];
    final guestPackets = <Map<String, dynamic>>[];
    late final OculumLiteCoop host;
    final guest = OculumLiteCoop(
      runId: runId,
      localAccount: _account(1),
      localSessionId: _session(1),
      epoch: 5,
      send: (packet) async {
        guestPackets.add(packet);
        host.receive(
          packet,
          account: _account(1),
          sessionId: _session(1),
          verifiedMaster: false,
        );
        return true;
      },
    );
    host = OculumLiteCoop(
      runId: runId,
      localAccount: authorityAccount,
      localSessionId: authoritySession,
      epoch: 5,
      authority: world,
      send: (packet) async {
        if (packet['kind'] == 'playState') {
          packets.add(packet);
          guest.receive(
            packet,
            account: authorityAccount,
            sessionId: authoritySession,
            verifiedMaster: true,
          );
        }
        return true;
      },
    );
    addTearDown(host.dispose);
    addTearDown(guest.dispose);

    Future<Map<String, dynamic>> nextAfter(int previous, String body) async {
      final timer = Stopwatch()..start();
      while (timer.elapsed < const Duration(seconds: 6)) {
        for (final packet in packets.skip(previous)) {
          if (packet.containsKey(body)) return packet;
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      fail('No packet body $body after $previous observations');
    }

    void announceLegacy() {
      host.receive(
        {'runId': runId, 'kind': 'playJoin', 'epoch': 5},
        account: _account(1),
        sessionId: 'old-viewer-same-account',
        verifiedMaster: false,
      );
    }

    host.start();
    guest.start();
    final compact = await nextAfter(0, 'worldWithShortOrigins');
    expect(guestPackets.first['shortProjectileOrigins'], isTrue);
    expect(compact['world'], isNull);
    expect(
      guest.run!.projectiles.single.origin,
      world.projectiles.single.origin,
    );

    final beforeLegacy = packets.length;
    announceLegacy();
    final fallback = await nextAfter(beforeLegacy, 'world');
    expect(fallback['worldWithShortOrigins'], isNull);
    expect(guest.run, isNotNull);
    expect(
      guest.run!.projectiles.single.origin,
      world.projectiles.single.origin,
    );

    // The upgraded device continues advertising independently of the older one.
    final whileMixed = packets.length;
    guest.setTransportReady(false);
    guest.setTransportReady(true);
    await nextAfter(whileMixed, 'world');

    final afterMixed = packets.length;
    final resumed = await nextAfter(afterMixed, 'worldWithShortOrigins');
    expect(resumed['world'], isNull);
  });
}
