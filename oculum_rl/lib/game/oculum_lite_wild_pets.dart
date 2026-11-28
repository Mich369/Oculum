part of 'oculum_lite_run.dart';

typedef LiteWildPetEncounter = ({
  LiteCompanion species,
  Point<double> position,
});

extension LiteWildPetSpecies on LiteCompanion {
  bool get wildRecruitable =>
      this == LiteCompanion.armadilloCompagno ||
      this == LiteCompanion.moscaCompagna;
}

extension LiteWildPets on LiteRun {
  /// The encounter lives on the forest detour and is shared by the party.
  LiteWildPetEncounter? get wildPetEncounter {
    if (finished ||
        _areaDetour != _LiteAreaDetour.foresta ||
        achievements.contains(_wildPetClaim)) {
      return null;
    }
    const sites = [
      Point<double>(13.25, 19.25),
      Point<double>(14.45, 18.85),
      Point<double>(16.3, 20.1),
    ];
    for (final site in sites) {
      if (_blocked(site, .45)) continue;
      final species = (seed ^ (seed >> 10) ^ stage).isEven
          ? LiteCompanion.armadilloCompagno
          : LiteCompanion.moscaCompagna;
      return (species: species, position: site);
    }
    return null;
  }

  String get _wildPetClaim => 'incontro-pet-$inputArena';

  bool canRecruitWildPet([LiteCoopFighter? fighter]) =>
      _recruitableWildPet(fighter) != null;

  LiteWildPetEncounter? _recruitableWildPet(LiteCoopFighter? fighter) {
    final encounter = wildPetEncounter;
    if (encounter == null ||
        (fighter?.hp ?? hp) <= 0 ||
        fighter != null &&
            (!fighter.connected || !coopFighters.contains(fighter))) {
      return null;
    }
    final at = fighter?.position ?? position;
    if (LiteRun._distanceSquared(at, encounter.position) > 1.65 * 1.65 ||
        _lineBlocked(at, encounter.position) ||
        clones.any(
          (pet) =>
              pet.ownerId == (fighter?.id ?? 0) &&
              pet.companion == encounter.species,
        )) {
      return null;
    }
    return encounter;
  }

  bool recruitWildPet([LiteCoopFighter? fighter]) {
    final encounter = _recruitableWildPet(fighter);
    if (encounter == null) return false;
    achievements.add(_wildPetClaim);
    achievements.add(_petDiscoveryKey(encounter.species, fighter?.account));
    _bringPet(encounter.species, near: encounter.position, fighter: fighter);
    message = '${encounter.species.label} si unisce al gruppo.';
    return true;
  }

  Set<LiteCompanion> discoveredPetsFor({String? guestAccount}) {
    if (guestAccount == null) return discoveredPets;
    return {
      for (final pet in LiteCompanion.values)
        if (pet.discovery != null &&
            achievements.contains(
              _petDiscoveryKey(pet, pet.wildRecruitable ? guestAccount : null),
            ))
          pet,
    };
  }

  String _petDiscoveryKey(LiteCompanion pet, String? account) =>
      account == null ? pet.unlockKey : '${pet.unlockKey}-ospite-$account';

  bool _wildPetStrike(
    LiteClone pet,
    LiteEnemy target,
    Point<double> direction,
    double training,
  ) {
    final species = pet.companion;
    if (species == null || !species.wildRecruitable) return false;
    final damage = species.damage * pet.damageScale * (1 + training);
    final at = pet.position;
    pet._poseAim = direction;
    if (species == LiteCompanion.moscaCompagna) {
      pet
        ..cooldown = 2.0
        .._swing = .45;
      _bestiaryRing(
        at,
        direction,
        2.2,
        damage,
        .38,
        pet.id,
        minDot: -.30,
        fromCompanion: true,
      );
    } else {
      pet
        ..cooldown = 1.45
        .._swing = .40;
      _encounterNoise(at, 4.0);
      _hitEnemy(
        target,
        damage,
        ownerCanHeal: false,
        sourceCloneId: pet.id,
        impactFrom: at,
        launch: 1.0,
      );
      _bestiaryCue(LiteBestiaryCue.roll, at, direction, 1.65, pet.id);
    }
    return true;
  }
}
