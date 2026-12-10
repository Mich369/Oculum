part of 'oculum_lite_run.dart';

const liteResertchName = 'Resertch';
const liteResertchWorkshopLabel = 'Officina $liteResertchName';

enum LiteReysercthMod {
  // The old names remain readable in existing checkpoints. They are never sold.
  rinforzo('Rinforzo'),
  propulsore('Rinforzo con propulsore'),
  acceleratore('Acceleratore'),
  estensore('Estensore');

  const LiteReysercthMod(this.label);
  final String label;
  static const vitality = 1.08;
  static const power = 1.08;
  static const push = 3.0;
  static const acceleratorAttackSpeed = 1.15;
  static const acceleratorDashSpeed = 1.20;
  static const extenderWeaponReach = 1.20;
  static const forSale = [acceleratore, estensore];
  static const standardPrice = 60;
  static const discountPercent = 30;
  static const discountedPrice = standardPrice * (100 - discountPercent) ~/ 100;

  String get description => switch (this) {
    acceleratore =>
      '+15% velocità d’attacco e +20% distanza dello scatto normale. '
          'Si combina con Materia e i bonus di cadenza. '
          'Il recupero dello scatto resta 1,1 s. Le traversate tra piazzole mantengono le loro regole.',
    estensore =>
      '+20% portata per attacchi corpo a corpo e proiettili delle armi. '
          'Si combina con Volontà e gli altri bonus di portata. '
          'Le aree fisse di Art e pergamene mantengono il proprio raggio.',
    rinforzo || propulsore => '',
  };
}

extension LiteReysercthEncounter on LiteRun {
  Point<double>? get reysercthPosition =>
      usesExplorableFloor && biome == LiteBiome.postea && !finished
      ? secretFloor?._reysercth ??
            floorPoint(LiteFloorExploration._encounterPoint)
      : null;

  bool hasRaysertchDiscount([LiteCoopFighter? fighter]) =>
      (fighter?.supply ?? supply)._raysertchScientistVictory;

  void carryRaysertchVictory(bool earned, [LiteCoopFighter? fighter]) {
    if (earned) (fighter?.supply ?? supply)._raysertchScientistVictory = true;
  }

  int raysertchPrice([LiteCoopFighter? fighter]) =>
      hasRaysertchDiscount(fighter)
      ? LiteReysercthMod.discountedPrice
      : LiteReysercthMod.standardPrice;

  bool canSpeakToReysercth([LiteCoopFighter? fighter]) {
    final station = reysercthPosition;
    return station != null &&
        (fighter == null ? !hostDown : fighter.connected && !fighter.hired) &&
        (fighter?.hp ?? hp) > 0 &&
        (fighter?.supply ?? supply).reysercthMod == null &&
        (fighter?.position ?? position).distanceTo(station) < 1.65;
  }

  bool canBuyRaysertchMod(
    LiteReysercthMod choice, [
    LiteCoopFighter? fighter,
  ]) =>
      LiteReysercthMod.forSale.contains(choice) &&
      canSpeakToReysercth(fighter) &&
      (fighter?.obser ?? obser) >= raysertchPrice(fighter);

  bool acceptReysercthMod(LiteReysercthMod choice, [LiteCoopFighter? fighter]) {
    if (!canBuyRaysertchMod(choice, fighter)) return false;
    final cost = raysertchPrice(fighter);
    if (fighter == null) {
      obser -= cost;
    } else {
      fighter.obser -= cost;
    }
    (fighter?.supply ?? supply).reysercthMod = choice;
    message = '$liteResertchName · ${choice.label} installato per $cost Obser.';
    return true;
  }

  void _creditRaysertchDiscount(
    LiteCoopFighter? finisher, {
    required bool hostFinisher,
  }) {
    if (hostFinisher || !hostDown && _inPosteaLaboratory(position)) {
      supply._raysertchScientistVictory = true;
    }
    for (final fighter in coopFighters) {
      if (!fighter.hired &&
          fighter.connected &&
          (fighter == finisher ||
              fighter.hp > 0 && _inPosteaLaboratory(fighter.position))) {
        fighter.supply._raysertchScientistVictory = true;
      }
    }
  }
}
