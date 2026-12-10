import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

void main() {
  for (final (label, startsInRestHub) in [
    ('Piano 11 → Ristoro', false),
    ('Ristoro → Atto II', true),
  ]) {
    for (final players in [1, 2]) {
      test('$label clears the old room’s drops with $players players', () {
        final run =
            LiteRun(
                seed: 251,
                hero: LiteHero.evasore,
                weapon: LiteWeapon.spadaScudo,
                explorationRoutes: false,
                playerCount: players,
              )
              ..stage = LiteRun.secondActEntranceFloor
              ..stageClear = true
              ..enemies.clear()
              ..obstacles.clear();
        run.position = run.portalPosition;
        if (startsInRestHub) expect(run.enterRestHub(), isTrue);

        final limit = players == 1 ? 1 : 16;
        final candidates = LiteWeapon.values
            .where(
              (weapon) =>
                  weapon != run.weapon &&
                  weapon != LiteWeapon.armamentoNaturale,
            )
            .take(limit + 1)
            .toList();
        for (final weapon in candidates.take(limit)) {
          run.ownedWeapons.add(weapon);
          expect(run.dropInventoryItem('weapon:${weapon.name}'), isTrue);
        }
        expect(run.inventoryDrops, hasLength(limit));
        final abandoned = run.toJson()['inventoryDrops'] as List;

        run.position = run.portalPosition;
        expect(
          startsInRestHub
              ? run.enterSecondAct(LiteRealm.postea)
              : run.enterRestHub(),
          isTrue,
        );
        expect(run.inventoryDrops, isEmpty);
        expect(run.toJson().containsKey('inventoryDrops'), isFalse);

        final weapon = candidates.last;
        run.ownedWeapons.add(weapon);
        expect(run.dropInventoryItem('weapon:${weapon.name}'), isTrue);
        expect(run.inventoryDrops.single.item.weapon, weapon);
        final legacy = run.toJson();
        final current = legacy['inventoryDrops'] as List;
        legacy['inventoryDrops'] = [...abandoned, ...current];
        final recovered = LiteRun.fromJson(legacy);
        expect(recovered.inventoryDrops.single.item.weapon, weapon);
        expect(recovered.toJson()['inventoryDrops'], hasLength(1));
      });
    }
  }
}
