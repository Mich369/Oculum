import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

const _account = 'condizioni';
const _bodyAt = Point<double>(15, 11);
const _allyAt = Point<double>(23, 11);

LiteCoopFighter? _actor(LiteRun run, bool guest) =>
    guest ? run.coopFighter(_account)! : null;

void _step(LiteRun run, double seconds, {bool guestBlock = false}) {
  for (var elapsed = 0.0; elapsed < seconds - 1e-8; elapsed += .025) {
    final guest = run.coopFighter(_account)!;
    expect(
      run.setCoopControls(
        _account,
        const Point(0, 0),
        guest.position + const Point(1, 0),
        attack: false,
        block: guestBlock,
      ),
      isTrue,
    );
    run.step(min(.025, seconds - elapsed));
  }
}

LiteRun _scene(bool guest) {
  final fresh = LiteRun(
    seed: 2,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.guanti,
    playerCount: 2,
    explorationRoutes: false,
  );
  expect(
    fresh.addCoopFighter(
      _account,
      'Ospite',
      LiteHero.ashley,
      LiteWeapon.guanti,
    ),
    isTrue,
  );
  final visitor = fresh.coopFighter(_account)!;
  if (guest) visitor.hp = 0;
  final frame = fresh.toJson()
    ..['eliteReleased'] = true
    ..['ghostVictories'] = <String>['slime:normal']
    ..['ghosts'] = [
      [guest ? visitor.id : 0, 12, 0, 0, 0, 0, 0, false, 9],
    ];
  if (!guest) frame['hp'] = 0;
  final run = LiteRun.fromJson(frame)
    ..position = guest ? _allyAt : _bodyAt
    ..enemies.clear()
    ..obstacles.clear()
    ..projectiles.clear()
    ..fauna.clear();
  run.coopFighter(_account)!.position = guest ? _bodyAt : _allyAt;
  expect(
    run.setCoopControls(
      _account,
      const Point(0, 0),
      run.coopFighter(_account)!.position,
      attack: false,
    ),
    isTrue,
  );
  final actor = _actor(run, guest);
  (actor?.supply ?? run.supply).restore({'soulEye': true});
  run.enemies.add(LiteEnemy(800, LiteEnemyKind.slime, _bodyAt, 80));
  for (var press = 0; press < 6; press++) {
    expect(run.tapGhostPossession(actor), isTrue);
  }
  expect(run.hasControlledGhostBody(actor), isTrue);
  expect(run.stabilizeGhostBody(actor), isTrue);
  return run;
}

LiteEnemy _body(LiteRun run) =>
    run.visibleFightBodies.singleWhere(run.isGhostPossessedBody);

LiteRun _restore(LiteRun run, {bool effects = false}) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: effects)))
      as Map<String, dynamic>,
);

void _hit(LiteRun run, LiteProjectileKind kind, {bool guestBlock = false}) {
  run.projectiles.add(
    LiteProjectile(
      position: _body(run).position - const Point(.1, 0),
      direction: const Point(1, 0),
      speed: 5,
      remaining: .6,
      damage: 4,
      fromEnemy: true,
      magic: true,
      kind: kind,
      carriesChill: kind == LiteProjectileKind.frostBolt,
    ),
  );
  _step(run, .025, guestBlock: guestBlock);
  expect(run.projectiles, isEmpty);
}

void main() {
  for (final guest in [false, true]) {
    final owner = guest ? 'guest' : 'host';
    test(
      'a possessed body gets poison and corrosion after a landed $owner hit',
      () {
        var run = _scene(guest);
        final body = _body(run);
        final life = body.hp;
        run.setGhostBodyBlock(true, _actor(run, guest));
        _hit(run, LiteProjectileKind.plagueAcidDart, guestBlock: guest);
        expect(body.hp, life);
        expect(body.conditions.grade(LiteCondition.avvelenato), 0);
        expect(body.conditions.grade(LiteCondition.corrosione), 0);

        run.setGhostBodyBlock(false, _actor(run, guest));
        _hit(run, LiteProjectileKind.plagueAcidDart);
        expect(body.hp, life - 4);
        expect(body.conditions.grade(LiteCondition.avvelenato), 1);
        expect(body.conditions.grade(LiteCondition.corrosione), 1);
        final pause = body.conditions.remaining(LiteCondition.corrosione);
        final damage = run.ghostStatus(_actor(run, guest))!.damageTaken;

        run = _restore(run, effects: guest);
        final restored = _body(run);
        expect(restored.conditions.remaining(LiteCondition.corrosione), pause);
        _step(run, 1);
        expect(restored.hp, life - 6);
        expect(
          run.ghostPossessionStatus(_actor(run, guest))?.bodyStabilized,
          isTrue,
        );
        expect(run.ghostStatus(_actor(run, guest))?.damageTaken, damage);
      },
    );

    test('chill freezes a possessed $owner body and expires after reload', () {
      var run = _scene(guest);
      final body = _body(run);
      for (var shot = 0; shot < 3; shot++) {
        _hit(run, LiteProjectileKind.frostBolt);
      }
      expect(body.conditions.grade(LiteCondition.rallentamentoGelido), 3);
      expect(body.conditions.frozen, isTrue);
      run = _restore(run, effects: guest);
      final restored = _body(run);
      final target = restored.position + const Point(1, 0);
      final actor = _actor(run, guest);
      expect(restored.conditions.frozen, isTrue);
      expect(run.dashGhostBody(target, actor), isFalse);
      _step(run, LiteCondition.congelamento.duration + .025);
      expect(restored.conditions.frozen, isFalse);
      expect(run.dashGhostBody(target, actor), isTrue);
    });
  }
}
