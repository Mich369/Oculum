part of 'oculum_lite_run.dart';

class _LiteRarePetBond {
  const _LiteRarePetBond(this.attributes, this.life);

  final LiteAttributes attributes;
  final double life;

  List<num> get frame => [
    life,
    for (final attribute in LiteAttribute.values) attributes[attribute],
  ];

  static _LiteRarePetBond? read(Object? value) {
    if (value is! List || value.length != 5) return null;
    final life = _num(value.first);
    if (!life.isFinite || life < 1) return null;
    return _LiteRarePetBond(
      LiteAttributes(
        resilienza: _int(value[1]).clamp(1, 100000),
        volonta: _int(value[2]).clamp(1, 100000),
        materia: _int(value[3]).clamp(1, 100000),
        oculum: _int(value[4]).clamp(1, 100000),
      ),
      life,
    );
  }
}

extension LiteRarePetVendor on LiteRun {
  static const price = 180;
  static const multiplier = 1.85;
  static const label = 'Brigante dei pet';
  static const _stand = Point<double>(26, 13.1);
  static const catalogPets = [
    LiteCompanion.armadilloCompagno,
    LiteCompanion.moscaCompagna,
    LiteCompanion.lumin,
    LiteCompanion.saldino,
    LiteCompanion.divoramituMini,
  ];

  bool get rarePetSold => _rarePetSold;

  LiteCompanion? get rarePetOffer {
    if (_rarePetSold || finished || !restHub) return null;
    final random = _LiteRandom(seed ^ (stage + 1) * 62203 ^ 0x79c337)
      ..nextDouble()
      ..nextDouble();
    if (random.nextInt(100) >= 12) return null;
    return catalogPets[random.nextInt(catalogPets.length)];
  }

  Point<double>? get rarePetVendorPosition => rarePetOffer == null ? null : _stand;

  bool canSpeakToRarePetVendor([LiteCoopFighter? fighter]) {
    if (rarePetOffer == null ||
        (fighter?.hp ?? hp) <= 0 ||
        fighter != null && (!fighter.connected || !coopFighters.contains(fighter))) {
      return false;
    }
    final at = fighter?.position ?? position;
    return LiteRun._distanceSquared(at, _stand) <= 2.2 * 2.2 &&
        !_lineBlocked(at, _stand);
  }

  LiteAttributes rarePetQuote([LiteCoopFighter? fighter]) {
    final source = attributesOf(fighter);
    int scale(int attribute) => (attribute * multiplier).round();
    return LiteAttributes(
      resilienza: scale(source.resilienza),
      volonta: scale(source.volonta),
      materia: scale(source.materia),
      oculum: scale(source.oculum),
    );
  }

  bool buyRarePet([LiteCoopFighter? fighter]) {
    final pet = rarePetOffer;
    if (pet == null || !canSpeakToRarePetVendor(fighter) ||
        (fighter?.obser ?? obser) < price) {
      return false;
    }
    if (fighter == null) {
      obser -= price;
    } else {
      fighter.obser -= price;
    }
    _rarePetSold = true;
    final character = LiteRun.heroUnlockKey(LiteHero.brigantePet);
    achievements.add(fighter == null ? character : '$character:${fighter.account}');
    _bringPet(pet, near: _stand, fighter: fighter, rare: true);
    message = '${pet.label} raro si unisce alla run. La Brigante riparte.';
    return true;
  }

  void _refreshRarePet(LiteClone pet, LiteCoopFighter? owner) {
    final stats = rarePetQuote(owner);
    final newLife = (owner?.maxHp ?? maxHp) * multiplier;
    final before = pet._rarePetBond;
    if (before != null && before.life == newLife &&
        LiteAttribute.values.every((key) => before.attributes[key] == stats[key])) {
      return;
    }
    final lifeFraction = (pet.hp / pet.maxHp).clamp(0.0, 1.0);
    pet._rarePetBond = _LiteRarePetBond(stats, newLife);
    pet.hp = pet.maxHp * lifeFraction;
  }
}
