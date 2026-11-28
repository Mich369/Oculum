import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum_rl/game/oculum_lite_run.dart';

LiteRun forest(int seed, {int players = 1}) => LiteRun(
  seed: seed,
  hero: LiteHero.evasore,
  weapon: LiteWeapon.guanti,
  biome: LiteBiome.foresta,
  playerCount: players,
  explorationRoutes: true,
  suspendedRoutes: true,
);

void main() {
  test('the forest detour offers each canonical pet on different seeds', () {
    final pets = {
      for (var seed = 20; seed < 28; seed++)
        forest(seed).wildPetEncounter!.species,
    };
    expect(pets, {
      LiteCompanion.armadilloCompagno,
      LiteCompanion.moscaCompagna,
    });
    final plain = LiteRun(
      seed: 20,
      hero: LiteHero.evasore,
      weapon: LiteWeapon.guanti,
      biome: LiteBiome.foresta,
    );
    expect(plain.wildPetEncounter, isNull);
  });

  test('solo recruits once, on the ledge, and saves the pet', () {
    final world = forest(20);
    final encounter = world.wildPetEncounter!;
    expect(world.recruitWildPet(), isFalse);

    world.position = encounter.position;
    expect(world.canRecruitWildPet(), isTrue);
    expect(world.useRest(), isTrue);
    expect(world.recruitWildPet(), isFalse);
    expect(world.discoveredPets, contains(encounter.species));

    final restored = LiteRun.fromJson(world.toJson());
    final companion = restored.tradablePets().single;
    expect(companion.ownerId, 0);
    expect(companion.companion, encounter.species);
    expect(restored.wildPetEncounter, isNull);
  });

  test('co-op R credits the guest only and consumes the shared offer once', () {
    final world = forest(21, players: 2);
    expect(
      world.addCoopFighter(
        'guest',
        'Ospite',
        LiteHero.ashley,
        LiteWeapon.guanti,
      ),
      isTrue,
    );
    final guest = world.coopFighter('guest')!;
    final encounter = world.wildPetEncounter!;
    guest.position = encounter.position;
    const still = Point<double>(0, 0);

    for (var retry = 0; retry < 2; retry++) {
      expect(
        world.setCoopControls(
          guest.account,
          still,
          guest.position + const Point<double>(1, 0),
          attack: false,
          rest: true,
        ),
        isTrue,
      );
    }

    final replica = LiteRun.fromJson(world.toJson(includeEffects: true));
    final restoredGuest = replica.coopFighter('guest')!;
    expect(replica.tradablePets(), isEmpty);
    expect(
      replica.tradablePets(restoredGuest).single.companion,
      encounter.species,
    );
    expect(replica.discoveredPets, isNot(contains(encounter.species)));
    expect(
      replica.discoveredPetsFor(guestAccount: 'guest'),
      contains(encounter.species),
    );
    expect(
      replica.discoveredPetsFor(guestAccount: 'other'),
      isNot(contains(encounter.species)),
    );
    expect(replica.wildPetEncounter, isNull);
  });
}
