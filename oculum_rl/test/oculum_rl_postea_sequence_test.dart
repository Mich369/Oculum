import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_coop.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _runId = 'postea-sequence';
const _account = 'ospite';
const _idle = Point<double>(0, 0);

class _PosteaSession {
  _PosteaSession(this.world) {
    _bind();
  }

  LiteRun world;
  late OculumLiteCoop authority;
  int _input = 0;
  final observedGuards = <LiteEnemyKind>{};
  final observedMega = <LiteMegaPolloAttack>{};
  final observedScientist = <LitePosteaScientistAttack>{};
  LiteCoopFighter get guest => world.coopFighters.single;

  void _bind() {
    authority = OculumLiteCoop(
      runId: _runId,
      localAccount: 'master',
      authority: world,
      send: (_) async => true,
    );
  }

  void renew() {
    final old = authority;
    world = LiteRun.fromJson(
      jsonDecode(jsonEncode(world.toJson())) as Map<String, dynamic>,
    );
    _input = 0;
    _bind();
    old.dispose();
  }

  void control({
    Point<double> move = _idle,
    Point<double>? target,
    bool attack = false,
    bool hold = false,
    String? action,
  }) {
    final aim = target ?? guest.position;
    final input = ++_input;
    authority.receive(
      {
        'kind': 'playInput',
        'runId': _runId,
        'stage': world.stage,
        'arena': world.inputArena,
        'input': input,
        'move': [move.x, move.y],
        'aim': [aim.x, aim.y],
        'attack': attack,
        'holdAttack': hold,
        'slow': true,
        if (action != null)
          'restAction': {
            'id': input,
            'kind': 'posteaOrganization',
            'item': action,
          },
      },
      account: _account,
      sessionId: 'guest-transport',
      verifiedMaster: false,
    );
  }

  void step(double seconds, {Point<double> move = _idle, bool walk = false}) {
    world.step(seconds, move: move, walk: walk);
    for (final enemy in world.enemies) {
      if (world.posteaGuardWarning(enemy) != null)
        observedGuards.add(enemy.kind);
      if (enemy.megaPolloCue case final cue?) observedMega.add(cue.attack);
      if (enemy.scientistCue case final cue?) observedScientist.add(cue.attack);
    }
  }

  void walk(Iterable<Point<double>> points, {required bool withGuest}) {
    for (final target in points) {
      Point<double> at() => withGuest ? guest.position : world.position;
      for (var tick = 0; at().distanceTo(target) > .12 && tick < 650; tick++) {
        final delta = target - at();
        if (withGuest) {
          control(move: delta * (1 / delta.magnitude), target: target);
          step(.022);
        } else {
          step(.022, move: delta, walk: true);
        }
      }
      expect(
        at().distanceTo(target),
        lessThanOrEqualTo(.12),
        reason: '${withGuest ? 'Ospite' : 'Master'} verso $target da ${at()}',
      );
      control();
    }
  }

  void fight(LiteEnemy target, {required bool withGuest}) {
    var actualShot = false;
    for (var tick = 0; target.hp > 0 && tick < 6500; tick++) {
      if (tick % 6 == 0) {
        if (withGuest) {
          control(target: target.position, attack: tick == 0, hold: true);
        } else if (world.arrows == 0 && !world.reloading) {
          world.beginReload();
        } else {
          world.attack(target.position);
        }
      }
      step(.012);
      actualShot |= world.projectiles.any(
        (shot) =>
            !shot.fromEnemy &&
            shot.sourceCloneId == (withGuest ? guest.id : null),
      );
    }
    control();
    expect(
      actualShot,
      isTrue,
      reason: 'Attacco via ${withGuest ? 'ospite' : 'Master'}',
    );
    expect(target.hp, 0, reason: target.kind.name);
  }
}

void main() {
  test(
    'two actors complete the Postea chain and restore beyond the open gate',
    () {
      final origin =
          LiteRun(
              seed: 72241,
              biome: LiteBiome.postea,
              hero: LiteHero.evasore,
              weapon: LiteWeapon.arco,
              difficulty: LiteDifficulty.moltoFacile,
              playerCount: 2,
              explorationRoutes: true,
              suspendedRoutes: true,
            )
            ..stageClear = true
            ..position = const Point(108.8, 27)
            ..enemies.clear()
            ..fauna.clear()
            ..shield = 100000;
      expect(
        origin.addCoopFighter(
          _account,
          'Medico',
          LiteHero.curatorePeste,
          LiteWeapon.scettro,
        ),
        isTrue,
      );
      final session = _PosteaSession(origin);
      addTearDown(() => session.authority.dispose());
      LiteRun run() => session.world;
      LiteCoopFighter guest() => session.guest;
      guest()
        ..position = const Point(108.8, 27)
        ..obser = 200
        ..ascensionDust = 3
        ..shield = 100000;
      run().restHub = true;
      guest().position = run().restStationPoint(LiteRestStation.forge);
      for (var rank = 0; rank < 3; rank++) {
        expect(
          run().buyRestItem(LiteRestItem.tempra, fighter: guest()),
          isTrue,
        );
      }
      run().restHub = false;
      guest().position = const Point(108.8, 27);
      expect(guest().supply.forgeRank(LiteWeapon.scettro), 3);
      expect(run().supply.forgeRank(LiteWeapon.scettro), 0);
      expect(run().posteaOrganizationEntrance, isNull);

      // Isolate the unfinished secret-floor entrance. The remainder uses the live chain.
      final mega =
          LiteEnemy(
              608,
              LiteEnemyKind.megaPolloBionico,
              const Point(111.8, 27),
              380,
            )
            ..hp = 205
            ..cooldown = 100;
      run().enemies.add(mega);
      session.control(target: mega.position, attack: true);
      for (
        var tick = 0;
        run().projectiles.every((p) => p.fromEnemy) && tick < 100;
        tick++
      ) {
        run().step(.005);
      }
      final dart = run().projectiles.singleWhere((p) => !p.fromEnemy);
      expect(dart.kind, LiteProjectileKind.plagueAcidDart);
      expect(dart.sourceCloneId, guest().id);
      expect(guest().aim.x, closeTo(1, 1e-8));
      for (var tick = 0; mega.hp == 205 && tick < 80; tick++) {
        run().step(.005);
      }
      expect(mega.hp, closeTo(205 - dart.damage * 2, 1e-8));
      expect(mega.megaPolloPhase, 2);
      session.fight(mega, withGuest: true);
      expect(run().achievements, contains(LiteMegaPolloCombat.defeatKey));

      expect(run().interactPosteaOrganization(), isTrue);
      session.control(action: 'enter');
      expect(run().inPosteaOrganization(), isTrue);
      expect(run().inPosteaOrganization(guest()), isTrue);
      expect(run().enemies.where(run().isPosteaGuard), hasLength(3));
      expect(run().posteaOrganizationBossSite, isNull);
      final archive = run().posteaOrganizationTerminals.first.position;
      final pressure = run().posteaOrganizationTerminals.last.position;
      final north = [
        const Point<double>(160.55, 27),
        const Point<double>(160.55, 17.6),
        archive,
      ];
      final south = [
        const Point<double>(170.2, 27),
        const Point<double>(170.2, 36),
        pressure,
      ];

      session.walk(north, withGuest: true);
      session.control(action: 'archive');
      expect(run().posteaOrganizationTerminals.first.active, isFalse);
      final guards = run().enemies
          .where((e) => e.kind == LiteEnemyKind.guardiaMinorePostea)
          .toList();
      for (final guard in guards) {
        session.fight(guard, withGuest: true);
      }
      session.walk([archive], withGuest: true);
      session.control(action: 'archive');
      expect(run().posteaOrganizationTerminals.first.active, isTrue);
      expect(run().posteaOrganizationGateOpen, isFalse);

      session.walk(south, withGuest: false);
      expect(run().interactPosteaOrganization(), isFalse);
      final elite = run().enemies.singleWhere(
        (e) => e.kind == LiteEnemyKind.guardiaElitePostea,
      );
      session.fight(elite, withGuest: false);
      session.walk([pressure], withGuest: false);
      expect(run().interactPosteaOrganization(), isTrue);
      expect(run().posteaOrganizationGateOpen, isTrue);
      expect(run().posteaOrganizationBossSite, const Point(192, 25.75));

      const corridor = Point<double>(178.9, 27);
      const threshold = Point<double>(186, 27);
      session.walk([
        const Point(170.2, 36),
        const Point(170.2, 27),
        corridor,
        threshold,
      ], withGuest: false);
      session.walk([
        const Point(160.55, 17.6),
        const Point(160.55, 27),
        corridor,
        const Point(188.4, 27),
      ], withGuest: true);
      final scientist = run().enemies.singleWhere(
        (e) => e.kind == LiteEnemyKind.scienziatoPazzo,
      );
      final number = scientist.id;
      final hostPosition = run().position;
      final guestPosition = guest().position;
      expect(hostPosition.x, greaterThan(184));
      expect(guestPosition.x, greaterThan(184));

      final client = OculumLiteCoop(
        runId: _runId,
        localAccount: _account,
        send: (_) async => true,
      );
      addTearDown(client.dispose);
      client.receive(
        {
          'kind': 'playState',
          'runId': _runId,
          'frame': 1,
          'world': run().toJson(includeEffects: true),
        },
        account: 'master',
        sessionId: 'master-transport',
        verifiedMaster: true,
      );
      expect(client.run?.posteaOrganizationGateOpen, isTrue);
      expect(client.run?.position, hostPosition);
      expect(client.localFighter?.position, guestPosition);

      final oldGeometrySave = run().toJson();
      oldGeometrySave['posteaOrganization'] =
          (oldGeometrySave['posteaOrganization'] as List).take(2).toList();
      final legacy = LiteRun.fromJson(oldGeometrySave);
      expect(legacy.position, hostPosition);
      expect(legacy.coopFighters.single.position, guestPosition);
      expect(legacy.posteaOrganizationGateOpen, isTrue);
      expect(legacy.enemies.where(legacy.isPosteaGuard), isEmpty);

      session.renew();
      session.control();
      expect(run().position, hostPosition);
      expect(guest().position, guestPosition);
      expect(run().posteaOrganizationGateOpen, isTrue);
      expect(
        run().obstacles.any((wall) => wall.fixedMap && wall.left == 180.85),
        isFalse,
      );
      expect(run().enemies.where(run().isPosteaGuard), isEmpty);
      expect(
        run().enemies
            .singleWhere((e) => e.kind == LiteEnemyKind.scienziatoPazzo)
            .id,
        number,
      );
      session.walk([corridor, threshold], withGuest: false);

      final resumed = run().enemies.singleWhere(
        (e) => e.kind == LiteEnemyKind.scienziatoPazzo,
      );
      final before = run().crystals;
      session.fight(resumed, withGuest: true);
      expect(run().posteaScientistDefeated, isTrue);
      expect(run().crystals, before + 1);
      session.renew();
      session.control();
      expect(run().posteaOrganizationGateOpen, isTrue);
      expect(
        run().enemies.where((e) => e.kind == LiteEnemyKind.scienziatoPazzo),
        isEmpty,
      );
      expect(run().crystals, before + 1);
      session.walk([const Point(196, 30.75)], withGuest: true);
      session.control(action: 'leave');
      expect(run().inPosteaOrganization(guest()), isFalse);
      expect(run().inPosteaOrganization(), isTrue);
      expect(session.observedMega, isNotEmpty);
      expect(
        session.observedGuards,
        containsAll([
          LiteEnemyKind.guardiaMinorePostea,
          LiteEnemyKind.guardiaElitePostea,
        ]),
      );
      expect(
        session.observedScientist,
        containsAll(LitePosteaScientistAttack.values),
      );
    },
  );
}
