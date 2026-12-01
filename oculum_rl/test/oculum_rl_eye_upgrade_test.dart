import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun _scene({
  int hostBalance = 3,
  int guestBalance = 3,
  bool two = false,
  List<String> relics = const ['clownHammer', 'stillnessRing'],
}) {
  final run = LiteRun(
    seed: 104,
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
    playerCount: two ? 2 : 1,
  );
  if (two) {
    expect(
      run.addCoopFighter('guest', 'Ospite', LiteHero.evasore, LiteWeapon.arco),
      isTrue,
    );
  }
  run
    ..stageClear = true
    ..position = const Point(13, 11)
    ..enemies.clear()
    ..obstacles.clear()
    ..projectiles.clear();
  final frame = run.toJson()
    ..['eyeSymbols'] = hostBalance
    ..['secretRelics'] = {'': relics, if (two) 'guest': relics};
  if (two) {
    (frame['fighters'] as List).single
      ..['eyeSymbols'] = guestBalance
      ..['position'] = [13, 11];
  }
  return LiteRun.fromJson(frame);
}

LiteRun _reload(LiteRun run) => LiteRun.fromJson(
  jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
      as Map<String, dynamic>,
);

void _tick(LiteRun run, double seconds, {bool keepGuest = false}) {
  for (var i = 0; i < (seconds * 120).ceil(); i++) {
    if (keepGuest && i % 16 == 0) _signalGuest(run);
    run.step(1 / 120);
  }
}

void _signalGuest(LiteRun run) {
  final guest = run.coopFighter('guest')!;
  run.setCoopControls(
    guest.account,
    const Point(0, 0),
    guest.position + const Point(1, 0),
    attack: false,
  );
}

double _attackDamage(
  LiteRun run, {
  bool byGuest = false,
  LiteEnemyKind target = LiteEnemyKind.scostubandito,
}) {
  run
    ..stageClear = false
    ..position = byGuest ? const Point(11, 12) : const Point(17, 11)
    ..enemies.clear()
    ..obstacles.clear();
  final dummy = LiteEnemy(4100, target, const Point(19.1, 12.14), 500)
    ..stunned = 100;
  run.enemies.add(dummy);
  const aim = Point<double>(23, 11);
  if (byGuest) {
    final guest = run.coopFighter('guest')!..position = const Point(17, 11);
    expect(
      run.setCoopControls(guest.account, const Point(0, 0), aim, attack: true),
      isTrue,
    );
  } else {
    expect(run.attack(aim), isTrue);
  }
  _tick(run, .68);
  return dummy.maxHp - dummy.hp;
}

void main() {
  const ring = LiteEyeRelicUpgrade.stillnessRing;
  const hammer = LiteEyeRelicUpgrade.clownHammer;

  test('quotes authored choice and lets the owner defer both purchases', () {
    var run = _scene();
    expect(ring.cost, 1);
    expect(hammer.cost, 2);
    expect(ring.effectLabel(upgraded: false), contains('3 s'));
    expect(ring.effectLabel(upgraded: true), contains('2 s'));
    expect(hammer.effectLabel(upgraded: true), contains('+25%'));
    expect(run.canBuyEyeRelicUpgrade(ring), isTrue);
    expect(run.canBuyEyeRelicUpgrade(hammer), isTrue);
    _tick(run, .5);
    run = _reload(run);
    expect(run.eyeSymbolsOf(), 3);
    expect(run.eyeRelicUpgraded(ring), isFalse);
    expect(run.eyeRelicUpgraded(hammer), isFalse);
    expect(run.buyEyeRelicUpgrade(hammer), isTrue);
    expect(run.eyeSymbolsOf(), 1);
    expect(run.buyEyeRelicUpgrade(ring), isTrue);
    expect(run.eyeSymbolsOf(), 0);
    run = _reload(run);
    for (final upgrade in LiteEyeRelicUpgrade.values) {
      expect(run.eyeRelicUpgraded(upgrade), isTrue);
      expect(run.buyEyeRelicUpgrade(upgrade), isFalse);
    }
    expect(run.eyeSymbolsOf(), 0);
  });

  test('unowned, unaffordable or foreign purchases leave state intact', () {
    final empty = _scene(hostBalance: 1, relics: ['clownHammer']);
    expect(empty.buyEyeRelicUpgrade(ring), isFalse);
    expect(empty.buyEyeRelicUpgrade(hammer), isFalse);
    expect(empty.eyeSymbolsOf(), 1);
    expect(empty.toJson()['eyeRelicUpgrades'], isNull);
    final run = _scene(two: true);
    final foreign = _scene(two: true).coopFighter('guest')!;
    expect(run.buyEyeRelicUpgrade(ring, fighter: foreign), isFalse);
    run.suspendCoopControls();
    final guest = run.coopFighter('guest')!;
    expect(run.buyEyeRelicUpgrade(ring, fighter: guest), isFalse);
    expect(run.eyeSymbolsOf(guest), 3);
    expect(run.eyeSymbolsOf(), 3);
    expect(run.toJson()['eyeRelicUpgrades'], isNull);
  });

  test(
    'guest upgrade shortens the actual invisibility delay and restores it',
    () {
      var run = _scene(two: true);
      _signalGuest(run);
      var guest = run.coopFighter('guest')!;
      expect(run.buyEyeRelicUpgrade(ring, fighter: guest), isTrue);
      expect(run.eyeSymbolsOf(guest), 2);
      expect(run.eyeSymbolsOf(), 3);
      _tick(run, 1.85, keepGuest: true);
      expect(run.stillnessRingInvisible(guest.id), isFalse);
      _tick(run, .32, keepGuest: true);
      expect(run.stillnessRingInvisible(guest.id), isTrue);
      expect(run.stillnessRingInvisible(0), isFalse);
      run = _reload(run);
      guest = run.coopFighter('guest')!;
      expect(run.eyeSymbolsOf(guest), 2);
      expect(run.eyeRelicUpgraded(ring, guest), isTrue);
      expect(run.buyEyeRelicUpgrade(ring, fighter: guest), isFalse);
      expect(run.stillnessRingInvisible(guest.id), isTrue);
      expect(run.stillnessRingInvisible(0), isFalse);
      _tick(run, 3.02, keepGuest: true);
      expect(run.stillnessRingInvisible(0), isTrue);
      run.setCoopControls(
        guest.account,
        const Point(1, 0),
        guest.position + const Point(1, 0),
        attack: false,
      );
      expect(run.stillnessRingInvisible(guest.id), isFalse);
    },
  );

  test('only the buyer hammer has +25% applied orbiting damage', () {
    final baseHost = _attackDamage(_scene(two: true, relics: []));
    final baseGuest = _attackDamage(
      _scene(two: true, relics: []),
      byGuest: true,
    );
    final standardHost = _attackDamage(_scene(two: true));
    final standardGuest = _attackDamage(_scene(two: true), byGuest: true);
    LiteRun purchased() {
      final run = _scene(two: true);
      _signalGuest(run);
      final guest = run.coopFighter('guest')!;
      expect(run.buyEyeRelicUpgrade(hammer, fighter: guest), isTrue);
      expect(run.eyeSymbolsOf(guest), 1);
      expect(run.eyeSymbolsOf(), 3);
      return _reload(run);
    }

    final paidGuest = _attackDamage(purchased(), byGuest: true);
    final paidHost = _attackDamage(purchased());
    expect(standardHost, greaterThan(baseHost));
    expect(standardGuest, greaterThan(baseGuest));
    expect(paidHost, closeTo(standardHost, 1e-8));
    expect(
      paidGuest - baseGuest,
      closeTo((standardGuest - baseGuest) * 1.25, 1e-8),
    );
    final armored = _attackDamage(
      purchased(),
      byGuest: true,
      target: LiteEnemyKind.costrutto,
    );
    expect(armored, closeTo(paidGuest - 2, 1e-8));
  });
}
