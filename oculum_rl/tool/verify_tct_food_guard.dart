import 'dart:convert';
import 'dart:math';

import '../lib/game/oculum_lite_run.dart';
import '../lib/game/oculum_lite_tct_catalog.dart';
import '../lib/game/oculum_lite_tct_match.dart';
import '../lib/services/oculum_lite_progress.dart';

void check(bool value, String message) {
  if (!value) throw StateError(message);
}

void main() {
  var now = DateTime.utc(2026, 12, 1, 7);
  final match = LiteTctMatch.start(
    id: 'protezione-pranzo',
    hostSlot: 'host',
    mode: LiteTctMode.local,
    admitted: [
      LiteTctCatalog.admission(
        'host',
        const OculumLiteProgress(bestClearedFloor: 0),
      ),
      LiteTctCatalog.admission('guest', const OculumLiteProgress()),
    ],
    now: now,
  );
  const hero = (
    name: 'Evasore',
    hero: LiteHero.evasore,
    weapon: LiteWeapon.arco,
  );
  var run = LiteTctCombat.open(match, {'host': hero, 'guest': hero}, seed: 319);
  run.coopFighter('guest')!.hp = 0;
  run.advanceTct(now, seconds: 1 / 60);
  final receipt = run.buyTctOffer('guest', 'tavern', 'spiedino', 'food', now);
  check(receipt?.price == 38, 'Offer is purchasable at the normal price');
  now = now.add(match.shoppingRemaining!);
  run.advanceTct(now, seconds: 1 / 60);

  void hitBlocked() {
    final guest = run.coopFighter('guest')!;
    run.position = const Point(6, 7);
    guest.position = const Point(8, 7);
    check(
      run.setCoopControls(
        'guest',
        const Point(0, 0),
        run.position,
        attack: false,
        block: true,
      ),
      'Block intent belongs to buyer',
    );
    run.projectiles.add(
      LiteProjectile(
        position: const Point(7.5, 7),
        direction: const Point(1, 0),
        speed: 9,
        remaining: 1,
        damage: 30,
      ),
    );
    now = now.add(const Duration(milliseconds: 100));
    run.advanceTct(now, seconds: .10);
  }

  hitBlocked();
  check(
    run.coopFighter('guest')!.blockResistance == 88,
    '30 spent, 18 recovered',
  );
  check(run.blockResistance == 100, 'Opponent resistance is untouched');
  run = LiteRun.fromJson(
    jsonDecode(jsonEncode(run.toJson(includeEffects: true)))
        as Map<String, dynamic>,
  );
  hitBlocked();
  check(
    run.coopFighter('guest')!.blockResistance == 58,
    'One recovery survives checkpoint',
  );
  print(
    'Spiedino costa 38 e restituisce 18 Resistenza una volta nello scontro, anche dopo un rientro.',
  );
}
