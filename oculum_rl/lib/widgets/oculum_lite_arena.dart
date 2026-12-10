import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../game/oculum_lite_run.dart';
import '../game/oculum_lite_tct_catalog.dart';

import 'oculum_lite_appearance.dart';

export 'oculum_lite_appearance.dart';

part 'oculum_lite_creator_paint.dart';
part 'oculum_lite_combat_paint.dart';
part 'oculum_lite_boss_skull_paint.dart';
part 'oculum_lite_world_ink_paint.dart';
part 'oculum_lite_postea_props_paint.dart';
part 'oculum_lite_resertch_paint.dart';
part 'oculum_lite_suspended_paint.dart';
part 'oculum_lite_hires_paint.dart';
part 'oculum_lite_field_event_paint.dart';
part 'oculum_lite_room_finish.dart';
part 'oculum_lite_mother_nature_paint.dart';
part 'oculum_lite_bush_paint.dart';
part 'oculum_lite_assassin_fx.dart';
part 'oculum_lite_bandit_escape_paint.dart';
part 'oculum_lite_art_paint.dart';
part 'oculum_lite_actor_paint.dart';
part 'oculum_lite_brigante_paint.dart';
part 'oculum_lite_named_poses.dart';
part 'oculum_lite_core_hero_motion.dart';
part 'oculum_lite_ghost_paint.dart';
part 'oculum_lite_loose_prop_paint.dart';
part 'oculum_lite_revival_eye_paint.dart';
part 'oculum_lite_vampire_coffin_paint.dart';
part 'oculum_lite_plague_paint.dart';
part 'oculum_lite_playable_motion.dart';
part 'oculum_lite_encounter_motion.dart';
part 'oculum_lite_bunnys_motion.dart';
part 'oculum_lite_roster_finish.dart';
part 'oculum_lite_roster_motion.dart';
part 'oculum_lite_solar_motion.dart';
part 'oculum_lite_forest_postea_motion.dart';
part 'oculum_lite_weapon_paint.dart';
part 'oculum_lite_open_paint.dart';
part 'oculum_lite_idle_paint.dart';
part 'oculum_lite_frontier_paint.dart';
part 'oculum_lite_bestiary_paint.dart';
part 'oculum_lite_fayrek_gait_paint.dart';
part 'oculum_lite_pustryth_paint.dart';
part 'oculum_lite_patalpa_paint.dart';
part 'oculum_lite_assassin_paint.dart';
part 'oculum_lite_desert_eye_paint.dart';
part 'oculum_lite_secret_paint.dart';
part 'oculum_lite_secret_maze_paint.dart';
part 'oculum_lite_clown_hammer_paint.dart';

class OculumLiteBlockControl extends StatelessWidget {
  const OculumLiteBlockControl({
    super.key,
    required this.resistance,
    required this.capacity,
    required this.active,
    this.exposed = false,
    this.briganteHits,
    required this.onHeld,
  });

  final double resistance;
  final int capacity;
  final bool active;
  final bool exposed;
  final int? briganteHits;
  final ValueChanged<bool> onHeld;

  @override
  Widget build(BuildContext context) => Tooltip(
    message:
        'Tieni F per bloccare. Puoi attaccare tenendo il blocco: '
        'per 1 s i colpi consumano il 30% di Resistenza in più. '
        'Gli oggetti curativi restituiscono 10 Resistenza.'
        '${briganteHits == null ? '' : ' Al nono colpo in guardia spendi 10 Resistenza. Il fendente si apre a 200° e avanza per 20 m, curando gli alleati.'}',
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => onHeld(true),
      onPointerUp: (_) => onHeld(false),
      onPointerCancel: (_) => onHeld(false),
      child: Chip(
        avatar: Icon(active ? Icons.shield : Icons.shield_outlined, size: 17),
        backgroundColor: exposed && active
            ? const Color(0xff694c29)
            : active
            ? const Color(0xff284d5c)
            : null,
        label: Text(
          'F · Blocco ${resistance.ceil()}/$capacity'
          '${exposed && active ? ' · Esposto' : ''}'
          '${briganteHits == null ? '' : ' · $briganteHits/9'}',
        ),
      ),
    ),
  );
}

enum _LifeBarRole {
  enemy(Color(0xffe27471), Color(0xff4a2536)),
  ally(Color(0xff8bd78d), Color(0xff243d30)),
  sky(Color(0xff79caff), Color(0xff263b53)),
  gold(Color(0xfff3df5e), Color(0xff4c3b20)),
  violet(Color(0xffd18cf2), Color(0xff432c58)),
  ivory(Color(0xfff3eee3), Color(0xff453f3b)),
  cobalt(Color(0xff7084ff), Color(0xff2c325a)),
  copper(Color(0xfff9a061), Color(0xff512e20));

  static const playerSeats = [sky, gold, violet, ivory, cobalt, copper];

  const _LifeBarRole(this.fill, this.track);
  final Color fill;
  final Color track;
}

class OculumLitePlayerLifeBar extends StatelessWidget {
  const OculumLitePlayerLifeBar({super.key, required this.value, this.seat});

  final double value;
  final int? seat;

  @override
  Widget build(BuildContext context) {
    final role = _LifeBarRole.playerSeats[seat ?? 0];
    return LinearProgressIndicator(
      value: value.clamp(0.0, 1.0),
      color: role.fill,
      backgroundColor: role.track,
      semanticsLabel: seat == null ? 'Vita' : 'Vita · Giocatore ${seat! + 1}',
    );
  }
}

/// Live terrain and actors for Oculum RL. Its camera also converts pointer
/// positions to the exact same world coordinates used by the combat engine.
class OculumLiteArena extends StatefulWidget {
  const OculumLiteArena({
    super.key,
    required this.run,
    this.appearance,
    this.guestAppearances = const {},
    this.view,
    this.onAim,
    this.onAttack,
    this.onAttackHeld,
    this.onTalent,
    this.focusAccount,
    this.showSecretRadar = true,
    this.wholeArena = false,
    this.animationLead = 0,
    this.openSceneLead = 0,
  });

  final LiteRun run;
  final OculumLiteAppearance? appearance;
  final Map<String, OculumLiteAppearance> guestAppearances;
  final Listenable? view;
  final ValueChanged<math.Point<double>>? onAim;
  final ValueChanged<math.Point<double>>? onAttack;
  final ValueChanged<bool>? onAttackHeld;
  final ValueChanged<math.Point<double>>? onTalent;
  final String? focusAccount;
  final bool showSecretRadar;
  final bool wholeArena;
  final double animationLead;
  final double openSceneLead;

  static const coverArt = ResizeImage(
    AssetImage('assets/oculum/lite/ripari-inchiostro.png'),
    width: 768,
    policy: ResizeImagePolicy.fit,
  );
  static const evasorFrames = AssetImage(
    'assets/oculum/lite/evasore-sprite.png',
  );
  static const evasorDirections = AssetImage(
    'assets/oculum/lite/evasore-arco-direzioni-ink.webp',
  );
  static const evasorStepA = AssetImage(
    'assets/oculum/lite/evasore-arco-direzioni-passo-a-ink.webp',
  );
  static const evasorStepB = AssetImage(
    'assets/oculum/lite/evasore-arco-direzioni-passo-b-ink.webp',
  );
  static const duplicatorFrames = AssetImage(
    'assets/oculum/lite/duplicatore-sprite.png',
  );
  static const duplicatorWeaponPoses = AssetImage(
    'assets/oculum/lite/clonatore-armi.png',
  );
  static const femininePoses = AssetImage(
    'assets/oculum/lite/clonatrice-armi.png',
  );
  static const feminineHeads = AssetImage(
    'assets/oculum/lite/clonatrice-volti.png',
  );
  static const ashleyWalk = AssetImage(
    'assets/oculum/lite/ashley-camminata-ink.webp',
  );
  static const ashleyFrames = AssetImage(
    'assets/oculum/lite/ashley-sprite.png',
  );
  static const duplicatorHeads = AssetImage(
    'assets/oculum/lite/clonatore-volti.png',
  );
  static const monsterArt = AssetImage(
    'assets/oculum/lite/mostri-inchiostro.png',
  );
  static const baghestArt = AssetImage('assets/oculum/lite/baghest.webp');
  static const baghestMotion = AssetImage(
    'assets/oculum/lite/baghest-andature-ink.webp',
  );
  static const baghestDirectionalArt = AssetImage(
    'assets/oculum/lite/baghest-8-matte-ink.png',
  );
  static const stareyesArt = AssetImage('assets/oculum/lite/arma-stareyes.png');
  static const weaponIcons = <LiteWeapon, AssetImage>{
    LiteWeapon.stareyes: stareyesArt,
    LiteWeapon.spadoneHires: AssetImage(
      'assets/oculum/lite/icon-arma-spadoneHires-ink.webp',
    ),
    LiteWeapon.spadaScudo: AssetImage(
      'assets/oculum/lite/arma-spada-scudo.webp',
    ),
    LiteWeapon.guanti: AssetImage('assets/oculum/lite/arma-guanti.webp'),
    LiteWeapon.scettro: AssetImage('assets/oculum/lite/arma-scettro.webp'),
    LiteWeapon.arco: AssetImage('assets/oculum/lite/arma-arco.webp'),
    LiteWeapon.chakram: AssetImage('assets/oculum/lite/arma-chakram.png'),
    LiteWeapon.beccoCaverna: AssetImage(
      'assets/oculum/lite/arma-beccoCaverna.png',
    ),
    LiteWeapon.falceFunerys: AssetImage(
      'assets/oculum/lite/arma-falceFunerys.png',
    ),
    LiteWeapon.bobinaPostea: AssetImage(
      'assets/oculum/lite/arma-bobinaPostea.png',
    ),
  };
  static const greenStoneArt = AssetImage(
    'assets/oculum/lite/cura-pietra.webp',
  );
  static const refinedGemArt = AssetImage('assets/oculum/lite/cura-gemma.webp');
  static const plasmaScrollArt = AssetImage(
    'assets/oculum/lite/pergamena-plasma.webp',
  );
  static const redScrollArt = AssetImage(
    'assets/oculum/lite/pergamena-rossa.webp',
  );

  static const revivalTokenArt =
      AssetImage(LiteInventoryItem.revivalTokenArtwork);
  static const lunarFragmentsArt =
      AssetImage(LiteInventoryItem.lunarFragmentsArtwork);
  static const radarArt = AssetImage('assets/oculum/lite/item-radar-ink.webp');
  static const potionArt =
      AssetImage('assets/oculum/lite/item-foglia-linfa-viva-ink.webp');
  static const dodgeArt = AssetImage('assets/oculum/lite/item-schivata-ink.webp');

  static AssetImage powerArt(LitePowerUp power) =>
      AssetImage('assets/oculum/lite/power-${power.name}-ink.webp');
  static const eyeSymbolsArt =
      AssetImage('assets/oculum/lite/item-simbolo-occhi-ink.webp');
  static final frozenTearArt = AssetImage(LiteFrozenTear.item.artwork!);
  static const dustArt = AssetImage('assets/oculum/lite/item-dust-ink.webp');

  static const actRelicArts = <LiteActRelic, AssetImage>{
    LiteActRelic.fendente: AssetImage('assets/oculum/lite/item-fendente-ink.webp'),
    LiteActRelic.iride: AssetImage('assets/oculum/lite/item-iride-ink.webp'),
    LiteActRelic.custodia: AssetImage('assets/oculum/lite/item-custodia-ink.webp'),
  };
  static const secretRelicArts = <LiteSecretRelic, AssetImage>{
    LiteSecretRelic.clownHammer: _clownHammerArt,
    LiteSecretRelic.stillnessRing: AssetImage('assets/oculum/lite/item-anello-ink.webp'),
    LiteSecretRelic.pocketWatch: AssetImage('assets/oculum/lite/item-orologio-ink.webp'),
  };

  static AssetImage? weaponDisplayArt(LiteWeapon item) =>
      weaponIcons[item] ?? weaponArt(item);

  static AssetImage restItemArt(LiteRestItem item) {
    if (item.weapon case final weapon?) return weaponDisplayArt(weapon)!;
    if (item.scroll case final scroll?) return AssetImage(scroll.artwork);
    return switch (item) {
      LiteRestItem.token => revivalTokenArt,
      LiteRestItem.radarSegreto => radarArt,
      LiteRestItem.occhioAnima => eyeSymbolsArt,
      LiteRestItem.lacrimaCongelata => frozenTearArt,
      LiteRestItem.artPlasma => plasmaScrollArt,
      LiteRestItem.artCorruzione => redScrollArt,
      _ => AssetImage('assets/oculum/lite/shop-${item.name}-ink.webp'),
    };
  }

  static AssetImage? tctOfferArt(LiteTctOffer offer) {
    if (offer.weapon case final weapon?) return weaponDisplayArt(weapon);
    if (offer.restItem case final item?) return restItemArt(item);
    return switch (offer.kind) {
      LiteTctOfferKind.potion => potionArt,
      LiteTctOfferKind.dodgeUpgrade => dodgeArt,
      _ => null,
    };
  }

  static AssetImage? dropIcon(LiteLoot item) => switch (item.kind) {
    LiteLootKind.healing || LiteLootKind.greenStone => greenStoneArt,
    LiteLootKind.refinedGreenGem => refinedGemArt,
    LiteLootKind.scroll when item.scroll != null => AssetImage(item.scroll!.artwork),
    LiteLootKind.weapon when item.weapon != null => weaponDisplayArt(item.weapon!),
    LiteLootKind.lunarSymbol => lunarFragmentsArt,
    _ => null,
  };
  static const banditGaits = AssetImage(
    'assets/oculum/lite/scostubandito-andature-6-ink.webp',
  );
  static const posteaMonsters = AssetImage(
    'assets/oculum/lite/mostri-postea.png',
  );
  static const groundArt = AssetImage(
    'assets/oculum/lite/arene-inchiostro.png',
  );
  static const posteaGroundTile = AssetImage(
    'assets/oculum/lite/terreno-postea-tile-ink.webp',
  );
  static const campoGroundTile = AssetImage(
    'assets/oculum/lite/terreno-campo-tile-ink.webp',
  );
  static const _groundTiles = {
    LiteBiome.campo: campoGroundTile,
    LiteBiome.foresta: AssetImage(
      'assets/oculum/lite/terreno-foresta-tile-ink.webp',
    ),
    LiteBiome.dungeon: AssetImage(
      'assets/oculum/lite/terreno-sotterraneo-tile-ink.webp',
    ),
    LiteBiome.postea: posteaGroundTile,
    LiteBiome.deserto: AssetImage(
      'assets/oculum/lite/terreno-deserto-tile-ink.webp',
    ),
    LiteBiome.orea: AssetImage(
      'assets/oculum/lite/terreno-orea-tile-ink.webp',
    ),
  };

  static const _secretDrownedGroundArt = AssetImage(
    'assets/oculum/lite/terreno-segreto-affogato-tile-ink.webp',
  );
  static const _secretFlyingGroundArt = AssetImage(
    'assets/oculum/lite/terreno-segreto-isole-tile-ink.webp',
  );

  static const _sunkenChapterGroundArt = AssetImage(
    'assets/oculum/lite/terreno-sommerso-tile-ink.webp',
  );

  static const _cloudChapterGroundArt = AssetImage(
    'assets/oculum/lite/terreno-nuvole-rocciose-tile-ink.webp',
  );

  static AssetImage? _groundTileFor(LiteRun run) {
    if (run.secretFloor case final floor?) {
      if (run.usesExpandedSecretFloor) {
        return switch (floor.plane) {
          'affogato' => _secretDrownedGroundArt,
          'isole' => _secretFlyingGroundArt,
          'ghiaccio' => _groundTiles[LiteBiome.deserto],
          'foresta_elementale' => _groundTiles[LiteBiome.foresta],
          'postea' => _groundTiles[LiteBiome.postea],
          _ => _groundTiles[LiteBiome.dungeon],
        };
      }
      return switch (floor.plane) {
        'foresta_elementale' => _groundTiles[LiteBiome.foresta],
        'postea' => _groundTiles[LiteBiome.postea],
        'sotterraneo_maggiore' => _groundTiles[LiteBiome.dungeon],
        _ => null,
      };
    }
    if (run.restHub || run.inSolarDungeon) return null;
    if (run.thirdEncounter case final encounter?) {
      if (!run.usesSuspendedFloor) return null;
      return switch (encounter.region) {
        LiteThirdRegion.sommerso => _sunkenChapterGroundArt,
        LiteThirdRegion.nuvole => _cloudChapterGroundArt,
        LiteThirdRegion.oblio => null,
      };
    }
    final banditScene = run.goblinCamp || run.inBanditEscape;
    return switch ((run.realm, banditScene)) {
      (null, true) => _groundTiles[LiteBiome.campo],
      (null, false) => _groundTiles[run.biome],
      (LiteRealm.postea, false) => _groundTiles[LiteBiome.postea],
      _ => null,
    };
  }
  static const propArt = AssetImage(
    'assets/oculum/lite/oggetti-inchiostro.png',
  );
  static AssetImage? weaponArt(LiteWeapon item) {
    if (item == LiteWeapon.armamentoNaturale ||
        item == LiteWeapon.spadoneHires) return null;
    if (item.frontierWeapon || item == LiteWeapon.chakram ||
        item == LiteWeapon.stareyes) return weaponIcons[item];
    if (item.isMilestone || const {
      LiteWeapon.piccaOssidiana,
      LiteWeapon.balestraRunica,
      LiteWeapon.fucileScostubandito,
      LiteWeapon.cheleRasvyr,
      LiteWeapon.piccaVaitern,
      LiteWeapon.vergaCorvina,
      LiteWeapon.martelloForgia,
      LiteWeapon.spadoneBrigante,
    }.contains(item)) {
      return AssetImage('assets/oculum/lite/icon-arma-${item.name}-ink.webp');
    }
    return AssetImage('assets/oculum/lite/arma-${item.name}.png');
  }

  static const lootArt = AssetImage('assets/oculum/lite/bottino-ink.png');
  static const infernalArt = AssetImage('assets/oculum/lite/infernali-ink.png');
  static const megaPolloArmoredArt = AssetImage(
    'assets/oculum/lite/mega-pollo-corazza-8-ink.png',
  );
  static const megaPolloFracturedArt = AssetImage(
    'assets/oculum/lite/mega-pollo-nucleo-8-ink.png',
  );
  static const scientistDirectionalArt = AssetImage(
    'assets/oculum/lite/scienziato-pazzo-8-ink.png',
  );
  static const posteaGuardsInk = AssetImage(
    'assets/oculum/lite/guardie-postea-8-ink.png',
  );
  static const lusierArt = AssetImage('assets/oculum/lite/lusier-iii-ink.webp');
  static const bunnysArt = AssetImage(
    'assets/oculum/lite/bunnys-expressive-h.webp',
  );
  static const bunnysGait = AssetImage(
    'assets/oculum/lite/bunnys-andature-ink.webp',
  );
  static const erratoMotion = AssetImage(
    'assets/oculum/lite/scostubanditi-errati-andature-ink.webp',
  );
  static const idleScenes = AssetImage('assets/oculum/lite/attese-ink.webp');
  static const assassinBox = AssetImage(
    'assets/oculum/lite/scatola-ricognizione-ink.webp',
  );
  static const assassinMotion = AssetImage(
    'assets/oculum/lite/assassino-andature-ink.webp',
  );
  static const assassinTacticalMotion = AssetImage(
    'assets/oculum/lite/assassino-tattico-andature-ink.webp',
  );
  static const costruttoMinoreMotion = AssetImage(
    'assets/oculum/lite/costrutto-minore-andature-ink.webp',
  );
  static const canonicalVariantBodies = <LiteEnemyKind, AssetImage>{
    LiteEnemyKind.golemCarne: AssetImage(
      'assets/oculum/lite/golem-carne-varianti-ink.webp',
    ),
    LiteEnemyKind.rondineGuglie: AssetImage(
      'assets/oculum/lite/rondine-guglie-varianti-ink.webp',
    ),
    LiteEnemyKind.gambio: AssetImage(
      'assets/oculum/lite/gambio-varianti-ink.webp',
    ),
  };
  static const bestiaryBodies = <LiteEnemyKind, AssetImage>{
    LiteEnemyKind.fayrek: AssetImage('assets/oculum/lite/fayrek-ink.webp'),
    LiteEnemyKind.mudBoar: AssetImage(
      'assets/oculum/lite/cinghiale-fango-ink.webp',
    ),
    LiteEnemyKind.bipedMudBoar: AssetImage(
      'assets/oculum/lite/cinghiale-fango-bipede-ink.webp',
    ),
    LiteEnemyKind.golemCarne: AssetImage(
      'assets/oculum/lite/golem-carne-ink.webp',
    ),
    LiteEnemyKind.rondineGuglie: AssetImage(
      'assets/oculum/lite/rondine-guglie-ink.webp',
    ),
    LiteEnemyKind.gambio: AssetImage('assets/oculum/lite/gambio-ink.webp'),
    LiteEnemyKind.pustryth: AssetImage(
      'assets/oculum/lite/pustryth-andature-ink.webp',
    ),
    LiteEnemyKind.miruscyrus: AssetImage(
      'assets/oculum/lite/miruscyrus-movimento-ink.webp',
    ),
    LiteEnemyKind.solrel: AssetImage(
      'assets/oculum/lite/solrel-volo-expressive-ink.webp',
    ),
    LiteEnemyKind.moscaCampana: AssetImage(
      'assets/oculum/lite/mosca-campana-andature-ink.webp',
    ),
    LiteEnemyKind.armadilloCorazzato: AssetImage(
      'assets/oculum/lite/armadillo-corazzato-andature-ink.webp',
    ),
  };
  static const forgeMotion = AssetImage(
    'assets/oculum/lite/fabbro-forgia-ink.webp',
  );
  static const divoramituGait = AssetImage(
    'assets/oculum/lite/divoramitu-movimento-ink.webp',
  );
  static const veyrthMotion = AssetImage(
    'assets/oculum/lite/veyrth-movimento-ink.webp',
  );
  static const pysciGait = AssetImage(
    'assets/oculum/lite/pysciwarden-andature.webp',
  );
  static const cryptGaits = AssetImage(
    'assets/oculum/lite/funerys-gelycryn-andature.webp',
  );
  static const aerovyrGait = AssetImage(
    'assets/oculum/lite/aerovyr-andature-ink.webp',
  );
  static const posteaGaits = AssetImage(
    'assets/oculum/lite/postea-andature.webp',
  );
  static const lesserDemons = AssetImage(
    'assets/oculum/lite/demoni-minore-intermedio-andature.webp',
  );
  static const forestGait = AssetImage(
    'assets/oculum/lite/forest-demon-andature.webp',
  );
  static const redGait = AssetImage(
    'assets/oculum/lite/corrotto-rosso-andature.webp',
  );
  static const golemGait = AssetImage(
    'assets/oculum/lite/golem-andature-ink.webp',
  );
  static const devilGait = AssetImage(
    'assets/oculum/lite/diavolo-andature-ink.webp',
  );
  static const devilBow = AssetImage(
    'assets/oculum/lite/diavolo-arco-ink.webp',
  );
  static const devilBowGait = AssetImage(
    'assets/oculum/lite/diavolo-arco-andature-ink.webp',
  );
  static const demonGait = AssetImage(
    'assets/oculum/lite/demone-maggiore-andature-ink.webp',
  );
  static const demonBlades = AssetImage(
    'assets/oculum/lite/demone-maggiore-doppie-lame-ink.webp',
  );
  static const thirdMotion = AssetImage(
    'assets/oculum/lite/atto-tre-andature.webp',
  );
  static const smithCombat = AssetImage(
    'assets/oculum/lite/fabbro-giocabile-ink.webp',
  );
  static const smithFists = AssetImage(
    'assets/oculum/lite/fabbro-guanti-ink.webp',
  );
  static const smithBow = AssetImage(
    'assets/oculum/lite/fabbro-arco-ink.webp',
  );
  static const thirdGround = AssetImage(
    'assets/oculum/lite/arene-nuove-ink.webp',
  );
  static const thirdArt = AssetImage('assets/oculum/lite/act-three-ink.webp');
  static const thirdEncounters = AssetImage(
    'assets/oculum/lite/act-three-encounters.webp',
  );
  static const infernoGround = AssetImage('assets/oculum/lite/inferno.jpg');
  static const caramellaGround = AssetImage(
    'assets/oculum/lite/realm-caramella.jpg',
  );
  static const solarGaits = AssetImage(
    'assets/oculum/lite/guardie-solari-andature.webp',
  );
  static const solarArt = AssetImage('assets/oculum/lite/solari-ink.png');
  static const rosterFinish = AssetImage(
    'assets/oculum/lite/pose-finale-ink.webp',
  );
  static const rosterMotion = AssetImage(
    'assets/oculum/lite/roster-movimento-presa-pyrel-ink.webp',
  );
  static const solarGround = AssetImage(
    'assets/oculum/lite/dungeon-solare.jpg',
  );
  static const faunaArt = AssetImage('assets/oculum/lite/fauna-ink.png');
  static const mechanicalChickenArts = {
    LiteInkFinish.canonica: AssetImage(
      'assets/oculum/lite/pollo-meccanico-ink.png',
    ),
    LiteInkFinish.cremisi: AssetImage(
      'assets/oculum/lite/pollo-meccanico-cremisi.png',
    ),
    LiteInkFinish.patina: AssetImage(
      'assets/oculum/lite/pollo-meccanico-patina.png',
    ),
  };
  static const restGround = AssetImage('assets/oculum/lite/sala-riposo.jpg');
  static const hubArt = AssetImage('assets/oculum/lite/sala-npc.png');
  static const artTutor = AssetImage(
    'assets/oculum/lite/pittrice-art-corpo-intero.webp',
  );
  static const merchantArmorer = AssetImage(
    'assets/oculum/lite/mercante-armaiola-saluto-ink.webp',
  );
  static const merchantArmorerDirections = AssetImage(
    'assets/oculum/lite/mercante-armaiola-direzioni-ink.webp',
  );
  static const merchantGoblin = AssetImage(
    'assets/oculum/lite/mercante-goblin-saluto-ink.webp',
  );
  static const merchantGoblinDirections = AssetImage(
    'assets/oculum/lite/mercante-goblin-direzioni-ink.webp',
  );
  static const merchantRelicsMotion = AssetImage(
    'assets/oculum/lite/mercante-reliquie-ink.png',
  );
  static const artTutorMotion = AssetImage(
    'assets/oculum/lite/pittrice-art-saluto-ink.webp',
  );
  static const artTutorDirections = AssetImage(
    'assets/oculum/lite/pittrice-art-direzioni-ink.webp',
  );
  static const devilTutorMotion = AssetImage(
    'assets/oculum/lite/istruttore-diavolo-saluto-ink.webp',
  );
  static const posteaGround = AssetImage(
    'assets/oculum/lite/pavimento-postea-lastre-ink.webp',
  );
  static const shopAmphora = AssetImage(
    'assets/oculum/lite/anfora-mercante-ink.webp',
  );
  static const treasureChest = AssetImage(
    'assets/oculum/lite/baule-mimic-ink.webp',
  );
  static const devilTutor = AssetImage(
    'assets/oculum/lite/istruttore-diavolo-corpo-intero.webp',
  );
  static const nightActors = AssetImage(
    'assets/oculum/lite/lunari-e-forme.png',
  );
  static const newActors = AssetImage(
    'assets/oculum/lite/curatore-e-combattenti.png',
  );
  static const desertoGround = AssetImage(
    'assets/oculum/lite/arena-deserto.jpg',
  );
  static const oreaGround = AssetImage('assets/oculum/lite/arena-orea.jpg');

  static const archonGait = AssetImage(
    'assets/oculum/lite/arconte-andature-ink.webp',
  );
  static const archonArt = AssetImage(
    'assets/oculum/lite/arconte-delle-fratture.webp',
  );

  static const finalBossArt = AssetImage(
    'assets/oculum/lite/veyrth-inchiostro.png',
  );

  @override
  State<OculumLiteArena> createState() => _OculumLiteArenaState();
}

class _OculumLiteArenaState extends State<OculumLiteArena>
    with SingleTickerProviderStateMixin {
  final _skullAge = ValueNotifier<double>(double.infinity);
  late final Ticker _skullTicker;
  (int, String, double)? _skullEvent;
  double _skullInitialAge = 0;

  @override
  void initState() {
    super.initState();
    _skullTicker = createTicker(_animateSkull);
    widget.view?.addListener(_observeSkull);
    _observeSkull();
  }

  void _observeSkull() {
    final run = widget.run;
    final start = run.bossFloorSkullStartedAt;
    if (start == null) {
      _skullTicker.stop();
      _skullAge.value = double.infinity;
      return;
    }
    final key = (run.seed, run.inputArena, start);
    if (_skullEvent == key) return;
    _skullEvent = key;
    _skullTicker.stop();
    _skullInitialAge = math.max(0, run.time - start);
    _skullAge.value = _skullInitialAge;
    if (_skullInitialAge < LiteBossFloorSkull.breakupDuration) {
      _skullTicker.start();
    }
  }

  void _animateSkull(Duration elapsed) {
    final age = _skullInitialAge + elapsed.inMicroseconds / 1000000.0;
    _skullAge.value = age;
    if (age >= LiteBossFloorSkull.breakupDuration) _skullTicker.stop();
  }
  ui.Picture? _floor;
  final _hiddenSupportReveal = _HiddenSupportReveal();
  (
    int, int, LiteBiome, bool, bool, LiteRealm?, int, int, bool, String,
    bool, bool, bool, bool, bool,
  )?
  _floorKey;
  ImageStream? _coverStream;
  ImageInfo? _cover;
  ImageStream? _heroStream;
  ImageInfo? _frames;
  ImageStream? _monsterStream;
  ImageInfo? _monsters;
  ImageStream? _posteaMonsterStream;
  ImageInfo? _posteaMonsters;
  ImageStream? _groundStream;
  ImageInfo? _ground;
  ImageStream? _bossStream;
  ImageInfo? _boss;
  ImageStream? _dupPoseStream;
  ImageInfo? _dupPoses;
  ImageStream? _femininePoseStream;
  ImageInfo? _femininePoses;
  ImageStream? _feminineHeadStream;
  ImageInfo? _feminineHeads;
  ImageStream? _propStream;
  ImageInfo? _props;
  ImageStream? _ashleyStream;
  ImageInfo? _ashley;
  ImageStream? _headStream;
  ImageInfo? _heads;
  final _extraStreams = <AssetImage, (ImageStream, ImageStreamListener)>{};
  final _extraImages = <AssetImage, ImageInfo>{};
  final _failedBestiaryArt = <AssetImage>{};
  bool _archonArtFailed = false;
  Set<AssetImage> _neededSecretArt = const {};
  bool _posteaArtFailed = false;
  final _weaponStreams = <LiteWeapon, (ImageStream, ImageStreamListener)>{};
  final _weapons = <LiteWeapon, ui.Image>{};
  final _weaponInfo = <LiteWeapon, ImageInfo>{};
  late final _coverListener = ImageStreamListener(
    (frame, synchronous) => _receiveArt(frame, synchronous, cover: true),
    onError: (_, _) {},
  );
  late final _heroListener = ImageStreamListener(
    (frame, synchronous) => _receiveArt(frame, synchronous, cover: false),
    onError: (_, _) {},
  );
  late final _monsterListener = ImageStreamListener((frame, synchronous) {
    _applyImage(frame, synchronous, () {
      _monsters?.dispose();
      _monsters = frame;
    });
  }, onError: (_, _) {});
  late final _posteaMonsterListener = ImageStreamListener(
    (frame, synchronous) {
      _applyImage(frame, synchronous, () {
        _posteaMonsters?.dispose();
        _posteaMonsters = frame;
        _posteaArtFailed = false;
      });
    },
    onError: (_, _) {
      if (mounted) setState(() => _posteaArtFailed = true);
    },
  );
  late final _groundListener = ImageStreamListener((frame, synchronous) {
    _applyImage(frame, synchronous, () {
      _ground?.dispose();
      _ground = frame;
      _floorKey = null;
    });
  }, onError: (_, _) {});
  late final _bossListener = ImageStreamListener((frame, synchronous) {
    _applyImage(frame, synchronous, () {
      _boss?.dispose();
      _boss = frame;
    });
  }, onError: (_, _) {});
  late final _femininePoseListener = ImageStreamListener((frame, synchronous) {
    _applyImage(frame, synchronous, () {
      _femininePoses?.dispose();
      _femininePoses = frame;
    });
  }, onError: (_, _) {});
  late final _feminineHeadListener = ImageStreamListener((frame, synchronous) {
    _applyImage(frame, synchronous, () {
      _feminineHeads?.dispose();
      _feminineHeads = frame;
    });
  }, onError: (_, _) {});
  late final _ashleyListener = ImageStreamListener((frame, synchronous) {
    _applyImage(frame, synchronous, () {
      _ashley?.dispose();
      _ashley = frame;
    });
  }, onError: (_, _) {});
  late final _propListener = ImageStreamListener((frame, synchronous) {
    _applyImage(frame, synchronous, () {
      _props?.dispose();
      _props = frame;
    });
  }, onError: (_, _) {});
  late final _dupPoseListener = ImageStreamListener((frame, synchronous) {
    _applyImage(frame, synchronous, () {
      _dupPoses?.dispose();
      _dupPoses = frame;
    });
  }, onError: (_, _) {});
  late final _headListener = ImageStreamListener((frame, synchronous) {
    _applyImage(frame, synchronous, () {
      _heads?.dispose();
      _heads = frame;
    });
  }, onError: (_, _) {});

  void _applyImage(ImageInfo frame, bool synchronous, VoidCallback apply) {
    if (!mounted) {
      frame.dispose();
    } else if (synchronous) {
      apply();
    } else {
      setState(apply);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stream = OculumLiteArena.coverArt.resolve(
      createLocalImageConfiguration(context),
    );
    if (_coverStream?.key != stream.key) {
      _coverStream?.removeListener(_coverListener);
      _coverStream = stream..addListener(_coverListener);
    }
    _resolveHero();
    final config = createLocalImageConfiguration(context);
    _monsterStream ??= (OculumLiteArena.monsterArt.resolve(config)
      ..addListener(_monsterListener));
    _posteaMonsterStream ??= (OculumLiteArena.posteaMonsters.resolve(config)
      ..addListener(_posteaMonsterListener));
    _dupPoseStream ??= (OculumLiteArena.duplicatorWeaponPoses.resolve(config)
      ..addListener(_dupPoseListener));
    _headStream ??= (OculumLiteArena.duplicatorHeads.resolve(config)
      ..addListener(_headListener));
    _resolveFeminineArt(config);
    _resolveAshleys(config);
    _propStream ??= (OculumLiteArena.propArt.resolve(config)
      ..addListener(_propListener));
    _groundStream?.removeListener(_groundListener);
    _groundStream = OculumLiteArena.groundArt.resolve(config)
      ..addListener(_groundListener);
    _bossStream?.removeListener(_bossListener);
    _bossStream = OculumLiteArena.finalBossArt.resolve(config)
      ..addListener(_bossListener);
    if (_extraStreams.isEmpty) {
      for (final art in [
        OculumLiteArena.newActors,
        OculumLiteArena.banditGaits,
        OculumLiteArena.baghestArt,
        OculumLiteArena.baghestMotion,
        OculumLiteArena.baghestDirectionalArt,
        OculumLiteArena.megaPolloArmoredArt,
        OculumLiteArena.megaPolloFracturedArt,
        OculumLiteArena.scientistDirectionalArt,
        OculumLiteArena.posteaGuardsInk,
        ...{
          for (final weapon in LiteWeapon.values)
            if (OculumLiteArena.weaponDisplayArt(weapon) case final icon?)
              icon,
        },
        for (final scroll in LiteScroll.values) AssetImage(scroll.artwork),
        OculumLiteArena.greenStoneArt,
        OculumLiteArena.refinedGemArt,
        OculumLiteArena.revivalTokenArt,
        OculumLiteArena.lunarFragmentsArt,
        OculumLiteArena.frozenTearArt,
        OculumLiteArena.nightActors,
        OculumLiteArena.lootArt,
        OculumLiteArena.hubArt,
        OculumLiteArena.artTutor,
        OculumLiteArena.artTutorMotion,
        OculumLiteArena.devilTutorMotion,
        OculumLiteArena.artTutorDirections,
        OculumLiteArena.merchantArmorer,
        OculumLiteArena.merchantArmorerDirections,
        OculumLiteArena.merchantGoblin,
        OculumLiteArena.merchantGoblinDirections,
        OculumLiteArena.merchantRelicsMotion,
        OculumLiteArena.posteaGround,
        OculumLiteArena.devilTutor,
        OculumLiteArena.shopAmphora,
        OculumLiteArena.treasureChest,
        _fieldEventArt,
        _restBasinArt,
        OculumLiteArena.restGround,
        OculumLiteArena.faunaArt,
        OculumLiteArena.solarArt,
        OculumLiteArena.solarGaits,
        ..._solarColossusArt.values,
        _clownHammerArt,
        _solarGuardianMaceArt,
        ..._forestPosteaMotionArt.values,
        OculumLiteArena.rosterFinish,
        OculumLiteArena.rosterMotion,
        OculumLiteArena.solarGround,
        OculumLiteArena.infernalArt,
        OculumLiteArena.lusierArt,
        OculumLiteArena.bunnysArt,
        OculumLiteArena.bunnysGait,
        OculumLiteArena.assassinMotion,
        OculumLiteArena.assassinBox,
        OculumLiteArena.idleScenes,
        OculumLiteArena.erratoMotion,
        OculumLiteArena.assassinTacticalMotion,
        ...OculumLiteArena.bestiaryBodies.values,
        ...OculumLiteArena.canonicalVariantBodies.values,
        OculumLiteArena.costruttoMinoreMotion,
        OculumLiteArena.forgeMotion,
        OculumLiteArena.smithCombat,
        OculumLiteArena.veyrthMotion,
        OculumLiteArena.golemGait,
        OculumLiteArena.redGait,
        OculumLiteArena.forestGait,
        _adultForestGaitArt,
        OculumLiteArena.lesserDemons,
        OculumLiteArena.posteaGaits,
        OculumLiteArena.aerovyrGait,
        OculumLiteArena.pysciGait,
        OculumLiteArena.cryptGaits,
        OculumLiteArena.devilGait,
        OculumLiteArena.demonGait,
        OculumLiteArena.divoramituGait,
        OculumLiteArena.thirdMotion,
        OculumLiteArena.thirdArt,
        OculumLiteArena.thirdGround,
        OculumLiteArena.thirdEncounters,
        OculumLiteArena.infernoGround,
        OculumLiteArena.caramellaGround,
        OculumLiteArena.desertoGround,
        OculumLiteArena.oreaGround,
        OculumLiteArena.archonArt,
        OculumLiteArena.archonGait,
      ]) {
        _resolveExtraImage(art, config);
      }
    }
    _resolveCoopHeroArt(config);
    if (_weaponStreams.isEmpty) {
      for (final weapon in LiteWeapon.values) {
        final art = OculumLiteArena.weaponArt(weapon);
        if (art == null) continue;
        final listener = ImageStreamListener((frame, synchronous) {
          _applyImage(frame, synchronous, () {
            _weaponInfo[weapon]?.dispose();
            _weaponInfo[weapon] = frame;
            _weapons[weapon] = frame.image;
          });
        }, onError: (_, _) {});
        final stream = art.resolve(config);
        _weaponStreams[weapon] = (stream, listener);
        stream.addListener(listener);
      }
    }
    _resolveSecretArt(config);
  }

  @override
  void didUpdateWidget(OculumLiteArena oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.view != widget.view) {
      oldWidget.view?.removeListener(_observeSkull);
      widget.view?.addListener(_observeSkull);
    }
    _observeSkull();
    if (oldWidget.run.hero != widget.run.hero) _resolveHero();
    final config = createLocalImageConfiguration(context);
    _resolveFeminineArt(config);
    _resolveAshleys(config);
    _resolveCoopHeroArt(config);
    _resolveSecretArt(config);
  }

  void _resolveSecretArt(ImageConfiguration config) {
    final run = widget.run;
    final floor = run.secretFloor;
    final id = floor?.encounter;
    final next = {
      if (OculumLiteArena._groundTileFor(run) case final tile?) tile,
      if (floor != null)
        for (final species in floor.waves.expand((wave) => wave))
          if (_secretBossAtlases[species] case final spec?) spec.asset,
      // Possessed bodies can travel beyond their original roster or be
      // restored from a checkpoint on a different floor.
      for (final body in run.visibleFightBodies)
        if (_secretBossAtlases[run.controlledGhostBodySecretId(body)]
            case final spec?)
          spec.asset,
      for (final ally in run.clones)
        if (_secretBossAtlases[ally.capturedMonster?.secretId] case final spec?)
          spec.asset,
      for (final impact in run.defeats)
        if (_secretBossAtlases[impact.secretId] case final spec?) spec.asset,
      if (id == 'secret_iridefice') _irideficeEffects,
      if (run.hasFloorWings) ...[
        _flyingWingGroundArt,
        _drownedWingGroundArt,
        _wingAccessoriesArt,
        for (final species in run.floorWingCreatureRoster)
          if (_secretBossAtlases[species] case final spec?) spec.asset,
      ],
    };
    for (final art in _neededSecretArt.difference(next)) {
      if (_extraStreams.remove(art) case (final stream, final listener)) {
        stream.removeListener(listener);
      }
      _extraImages.remove(art)?.dispose();
      art.evict(configuration: config);
    }
    for (final art in next.difference(_neededSecretArt)) {
      _resolveExtraImage(art, config);
    }
    _neededSecretArt = next;
  }

  final _pendingCanonicalMotion = <AssetImage>{};
  bool _loadingCanonicalMotion = false;

  void _requestCanonicalMotion(AssetImage art) {
    if (!mounted || _extraStreams.containsKey(art)) return;
    _pendingCanonicalMotion.add(art);
    _loadNextCanonicalMotion();
  }

  void _loadNextCanonicalMotion() {
    if (!mounted || _loadingCanonicalMotion || _pendingCanonicalMotion.isEmpty) {
      return;
    }
    _loadingCanonicalMotion = true;
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      if (!mounted || _pendingCanonicalMotion.isEmpty) {
        _loadingCanonicalMotion = false;
        return;
      }
      final art = _pendingCanonicalMotion.first;
      _pendingCanonicalMotion.remove(art);
      _resolveExtraImage(
        art,
        createLocalImageConfiguration(context),
        onLoadFinished: () {
          _loadingCanonicalMotion = false;
          _loadNextCanonicalMotion();
        },
      );
    });
    binding.ensureVisualUpdate();
  }

  void _resolveExtraImage(
    AssetImage art,
    ImageConfiguration config, {
    VoidCallback? onLoadFinished,
  }) {
    if (_extraStreams.containsKey(art)) return;
    final stream = art.resolve(config);
    var finished = onLoadFinished;
    void completeFirstFrame() {
      final callback = finished;
      finished = null;
      callback?.call();
    }

    final listener = ImageStreamListener(
      (frame, synchronous) {
        _applyImage(frame, synchronous && onLoadFinished == null, () {
          _extraImages[art]?.dispose();
          _extraImages[art] = frame;
          _failedBestiaryArt.remove(art);
          if (OculumLiteArena._groundTiles.containsValue(art) ||
              art == OculumLiteArena._secretDrownedGroundArt ||
              art == OculumLiteArena._secretFlyingGroundArt ||
              art == OculumLiteArena._sunkenChapterGroundArt ||
              art == OculumLiteArena._cloudChapterGroundArt ||
              art == OculumLiteArena.thirdGround ||
              art == OculumLiteArena.posteaGround ||
              art == OculumLiteArena.desertoGround ||
              art == OculumLiteArena.infernoGround ||
              art == OculumLiteArena.caramellaGround ||
              art == OculumLiteArena.solarGround ||
              art == OculumLiteArena.restGround ||
              art == OculumLiteArena.oreaGround ||
              art == _flyingWingGroundArt ||
              art == _drownedWingGroundArt ||
              art == _wingAccessoriesArt) {
            _floorKey = null;
          }
        });
        completeFirstFrame();
      },
      onError: (error, stack) {
        completeFirstFrame();
        if (!mounted) return;
        if (art == OculumLiteArena.archonArt) {
          setState(() => _archonArtFailed = true);
        } else if (OculumLiteArena.bestiaryBodies.containsValue(art)) {
          setState(() => _failedBestiaryArt.add(art));
        }
      },
    );
    _extraStreams[art] = (stream, listener);
    stream.addListener(listener);
  }

  void _resolveCoopHeroArt(ImageConfiguration config) {
    if (widget.run.enemies.any((enemy) => enemy.kind == LiteEnemyKind.patalpa) ||
        widget.run.clones.any(
          (ally) => ally.capturedMonster?.kind == LiteEnemyKind.patalpa,
        )) {
      _resolveExtraImage(_patalpaAtlasArt, config);
    }
    bool includes(LiteHero hero) =>
        widget.run.hero == hero ||
        widget.run.coopFighters.any((fighter) => fighter.hero == hero) ||
        widget.run.clones.whereType<LiteCoopFighter>().any((actor) => actor.hired && actor.hero == hero) ||
        hero == LiteHero.assassino && widget.run.bountyHunterPosition != null;

    if (includes(LiteHero.hires)) _resolveExtraImage(_hiresArtwork, config);
    for (final entry in _namedHeroMotion.entries) {
      if (includes(entry.key)) _resolveExtraImage(entry.value, config);
    }
    for (final motion in _CoreHeroMotion.values) {
      if (includes(motion.hero) ||
          motion == _CoreHeroMotion.pipistrello && includes(LiteHero.vampiro)) {
        _resolveExtraImage(motion.art, config);
      }
    }
    if (includes(LiteHero.brigantePet) || widget.run.rarePetVendorPosition != null) {
      _resolveExtraImage(_briganteCivilArt, config);
    }
    if (includes(LiteHero.brigantePet)) {
      _resolveExtraImage(_briganteArmedArt, config);
      _resolveExtraImage(_brigantePistolArt, config);
      _resolveExtraImage(_briganteSpinArt, config);
      _resolveExtraImage(_briganteOrbitArt, config);
      _resolveExtraImage(_briganteDaggerArt, config);
      _resolveExtraImage(_briganteAirArt, config);
    }
    if (includes(LiteHero.ashley)) {
      _resolveExtraImage(OculumLiteArena.ashleyWalk, config);
    }
    if (includes(LiteHero.fabbro)) {
      _resolveExtraImage(OculumLiteArena.smithFists, config);
      _resolveExtraImage(OculumLiteArena.smithBow, config);
    }
    if (includes(LiteHero.demoneMaggiore)) {
      _resolveExtraImage(OculumLiteArena.demonBlades, config);
    }
    if (includes(LiteHero.diavolo)) {
      _resolveExtraImage(OculumLiteArena.devilBow, config);
      _resolveExtraImage(OculumLiteArena.devilBowGait, config);
    }
    if (includes(LiteHero.evasore)) {
      _resolveExtraImage(OculumLiteArena.evasorFrames, config);
      _resolveExtraImage(OculumLiteArena.evasorDirections, config);
      _resolveExtraImage(OculumLiteArena.evasorStepA, config);
      _resolveExtraImage(OculumLiteArena.evasorStepB, config);
    }
    if (includes(LiteHero.duplicatore)) {
      _resolveExtraImage(OculumLiteArena.duplicatorFrames, config);
    }
    if (includes(LiteHero.polloMeccanico)) {
      for (final art in OculumLiteArena.mechanicalChickenArts.values) {
        _resolveExtraImage(art, config);
      }
    }
  }

  void _resolveAshleys(ImageConfiguration config) {
    if (!widget.run.coopFighters.any((actor) => actor.hero == LiteHero.ashley) &&
        !widget.run.clones.whereType<LiteCoopFighter>().any(
          (actor) => actor.hired && actor.hero == LiteHero.ashley,
        )) {
      return;
    }
    _ashleyStream ??= (OculumLiteArena.ashleyFrames.resolve(config)
      ..addListener(_ashleyListener));
  }

  void _resolveFeminineArt(ImageConfiguration config) {
    if (widget.appearance?.usesFeminineAtlas != true &&
        !widget.guestAppearances.values.any((look) => look.usesFeminineAtlas)) {
      return;
    }
    _femininePoseStream ??= (OculumLiteArena.femininePoses.resolve(config)
      ..addListener(_femininePoseListener));
    _feminineHeadStream ??= (OculumLiteArena.feminineHeads.resolve(config)
      ..addListener(_feminineHeadListener));
  }

  void _resolveHero() {
    final provider = switch (widget.run.hero) {
      LiteHero.evasore => OculumLiteArena.evasorFrames,
      LiteHero.duplicatore ||
      LiteHero.scostubandito => OculumLiteArena.duplicatorFrames,
      LiteHero.ashley => OculumLiteArena.ashleyFrames,
      _ => OculumLiteArena.duplicatorFrames,
    };
    final stream = provider.resolve(createLocalImageConfiguration(context));
    if (_heroStream?.key == stream.key) return;
    _heroStream?.removeListener(_heroListener);
    _frames?.dispose();
    _frames = null;
    _heroStream = stream..addListener(_heroListener);
  }

  void _receiveArt(ImageInfo frame, bool synchronous, {required bool cover}) {
    if (!mounted) {
      frame.dispose();
      return;
    }
    void replaceArt() {
      if (cover) {
        _cover?.dispose();
        _cover = frame;
      } else {
        _frames?.dispose();
        _frames = frame;
      }
    }

    if (synchronous) {
      replaceArt();
    } else {
      setState(replaceArt);
    }
  }

  ui.Picture _terrain(LiteRun run) {
    final secretBiome = run.secretEnvironmentBiome;
    final key = (
      run.seed,
      run.stage,
      (run.goblinCamp || run.inBanditEscape)
          ? LiteBiome.campo
          : run.realm == LiteRealm.postea
          ? LiteBiome.postea
          : run.biome,
      run.restHub,
      run.inSolarDungeon,
      run.realm,
      run.actRoom,
      run.thirdRoom,
      run.usesSuspendedFloor,
      run.inputArena,
      run.hiddenTreasureRoute != null && run.secretRoomRevealed,
      run.hasFloorWings,
      run.hiddenTreasureRare,
      run.usesExpandedSecretFloor,
      run.hasThirdSideRoute,
    );
    if (_floorKey != key) {
      _floor?.dispose();
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final groundTile =
          _extraImages[OculumLiteArena._groundTileFor(run)]?.image;
      void drawGround() {
        if (secretBiome != null) {
          _paintFloor(
            canvas,
            run.width.toDouble(),
            run.height.toDouble(),
            (run.seed, run.secretDepth, secretBiome),
            _ground?.image,
            null,
            groundTile: groundTile,
            tiledAtlas: true,
          );
          if (run.usesExpandedSecretFloor) _paintSecretPlaneWash(canvas, run);
          _paintInkWorldGround(canvas, run);
          return;
        }
        final chapterPanel =
            run.thirdEncounter?.region.index ??
            (run.realm == LiteRealm.postea ? 3 : null);
        final postea =
            key.$3 == LiteBiome.postea &&
                !key.$4 &&
                !key.$5 &&
                run.thirdEncounter == null
            ? _extraImages[OculumLiteArena.posteaGround]?.image
            : null;
        if (chapterPanel != null &&
            postea == null &&
            (groundTile == null || run.thirdEncounter != null)) {
          _paintChapterGround(
            canvas,
            run,
            chapterPanel,
            _extraImages[OculumLiteArena.thirdGround]?.image,
            groundTile: groundTile,
          );
        } else {
          _paintFloor(
            canvas,
            run.width.toDouble(),
            run.height.toDouble(),
            (key.$1, key.$2, key.$3),
            _ground?.image,
            postea ??
                (key.$4
                    ? _extraImages[OculumLiteArena.restGround]?.image
                    : key.$5
                    ? _extraImages[OculumLiteArena.solarGround]?.image
                    : key.$6 == LiteRealm.inferno
                    ? _extraImages[OculumLiteArena.infernoGround]?.image
                    : key.$6 == LiteRealm.caramella
                    ? _extraImages[OculumLiteArena.caramellaGround]?.image
                    : switch (key.$3) {
                        LiteBiome.deserto =>
                          _extraImages[OculumLiteArena.desertoGround]?.image,
                        LiteBiome.orea =>
                          _extraImages[OculumLiteArena.oreaGround]?.image,
                        _ => null,
                      }),
            groundTile: groundTile,
            tiledMetal: postea != null,
          );
        }
        _paintInkWorldGround(canvas, run);
      }

      if (run.usesSuspendedFloor) {
        _paintSuspendedTerrain(
          canvas, run, drawGround,
          flyingWing: _extraImages[_flyingWingGroundArt]?.image,
          drownedWing: _extraImages[_drownedWingGroundArt]?.image,
          wingProps: _extraImages[_wingAccessoriesArt]?.image,
        );
      } else {
        drawGround();
      }
      _floor = recorder.endRecording();
      _floorKey = key;
    }
    return _floor!;
  }

  @override
  void dispose() {
    widget.view?.removeListener(_observeSkull);
    _skullTicker.dispose();
    _skullAge.dispose();
    _floor?.dispose();
    _coverStream?.removeListener(_coverListener);
    _cover?.dispose();
    _heroStream?.removeListener(_heroListener);
    _frames?.dispose();
    _monsterStream?.removeListener(_monsterListener);
    _monsters?.dispose();
    _posteaMonsterStream?.removeListener(_posteaMonsterListener);
    _posteaMonsters?.dispose();
    _groundStream?.removeListener(_groundListener);
    _ground?.dispose();
    _bossStream?.removeListener(_bossListener);
    _boss?.dispose();
    _dupPoseStream?.removeListener(_dupPoseListener);
    _dupPoses?.dispose();
    _femininePoseStream?.removeListener(_femininePoseListener);
    _femininePoses?.dispose();
    _feminineHeadStream?.removeListener(_feminineHeadListener);
    _feminineHeads?.dispose();
    _ashleyStream?.removeListener(_ashleyListener);
    _ashley?.dispose();
    _propStream?.removeListener(_propListener);
    _props?.dispose();
    _headStream?.removeListener(_headListener);
    _heads?.dispose();
    for (final (stream, listener) in _extraStreams.values) {
      stream.removeListener(listener);
    }
    for (final info in _extraImages.values) {
      info.dispose();
    }
    for (final (stream, listener) in _weaponStreams.values) {
      stream.removeListener(listener);
    }
    for (final info in _weaponInfo.values) {
      info.dispose();
    }
    super.dispose();
  }

  Widget _viewport(BoxConstraints limits) {
    if (!limits.hasBoundedWidth || !limits.hasBoundedHeight) {
      return const SizedBox.shrink();
    }
    final size = limits.biggest;
    if (size.isEmpty) return const SizedBox.shrink();
    final run = widget.run;
    final archon = _extraImages[OculumLiteArena.archonArt]?.image;
    final needsArchon =
        run.visibleFightBodies.any(
          (enemy) =>
              enemy.kind == LiteEnemyKind.arconte &&
              !_secretBossAtlases.containsKey(run.secretEnemyId(enemy)),
        ) ||
        run.defeats.any(
          (impact) =>
              impact.enemyKind == LiteEnemyKind.arconte &&
              !_secretBossAtlases.containsKey(impact.secretId),
        );
    if (needsArchon && archon == null) {
      return ColoredBox(
        color: const Color(0xff181219),
        child: Center(
          child: Text(
            _archonArtFailed
                ? 'Immagine dell’Arconte non disponibile.'
                : 'Caricamento dell’Arconte…',
          ),
        ),
      );
    }
    final needsPostea =
        _posteaMonsters == null &&
        (run.visibleFightBodies.any((enemy) => _usesPosteaAtlas(enemy.kind)) ||
            run.clones.any((clone) => clone.companion == LiteCompanion.drone) ||
            _heroUsesPostea(run.hero) ||
            run.coopFighters.any((fighter) => _heroUsesPostea(fighter.hero)));
    if (needsPostea) {
      return ColoredBox(
        color: const Color(0xff181219),
        child: Center(
          child: Text(
            _posteaArtFailed
                ? 'Illustrazioni di Postea non disponibili.'
                : 'Caricamento delle creature di Postea…',
          ),
        ),
      );
    }
    for (final enemy in run.visibleFightBodies) {
      final art = OculumLiteArena.bestiaryBodies[enemy.kind];
      if (art == null || _extraImages.containsKey(art)) continue;
      return ColoredBox(
        color: const Color(0xff181219),
        child: Center(
          child: Text(
            _failedBestiaryArt.contains(art)
                ? 'Illustrazione della creatura non disponibile.'
                : 'Caricamento delle illustrazioni…',
          ),
        ),
      );
    }
    final focus = widget.focusAccount;
    final fighter = focus == null ? null : run.coopFighter(focus);
    math.Point<double> point(Offset offset) => _ArenaCamera(
      size,
      run,
      follow: fighter?.position,
      wholeArena: widget.wholeArena,
    ).screenToWorld(offset);

    return MouseRegion(
      cursor: SystemMouseCursors.precise,
      onHover: (event) => widget.onAim?.call(point(event.localPosition)),
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) {
          final world = point(event.localPosition);
          widget.onAim?.call(world);
          if ((event.buttons & kSecondaryMouseButton) != 0) {
            widget.onTalent?.call(world);
          } else if (event.kind != PointerDeviceKind.mouse ||
              (event.buttons & kPrimaryMouseButton) != 0) {
            if (event.kind == PointerDeviceKind.mouse &&
                !run.powerWellAt(world)) {
              widget.onAttackHeld?.call(true);
            }
            widget.onAttack?.call(world);
          }
        },
        onPointerUp: (event) {
          if ((event.buttons & kPrimaryMouseButton) == 0) {
            widget.onAttackHeld?.call(false);
          }
        },
        onPointerCancel: (_) => widget.onAttackHeld?.call(false),
        onPointerMove: (event) =>
            widget.onAim?.call(point(event.localPosition)),
        child: RepaintBoundary(
          child: CustomPaint(
            size: size,
            painter: _ArenaPaint(
              run,
              _terrain,
              widget.appearance ?? oculumLiteDefaultAppearance(run.hero),
              cover: _cover?.image,
              heroFrames: _frames?.image,
              ashleyFrames: _ashley?.image,
              evasoreFrames: _extraImages[OculumLiteArena.evasorFrames]?.image,
              props: _props?.image,
              monsters: _monsters?.image,
              banditGaits: _extraImages[OculumLiteArena.banditGaits]?.image,
              baghestArt: _extraImages[OculumLiteArena.baghestArt]?.image,
              dropImages: _extraImages,
              resetCanonicalMotionRequests: _pendingCanonicalMotion.clear,
              requestCanonicalMotion: _requestCanonicalMotion,
              posteaMonsters: _posteaMonsters?.image,
              bossArt: _boss?.image,
              archonArt: archon,
              newActors: _extraImages[OculumLiteArena.newActors]?.image,
              nightActors: _extraImages[OculumLiteArena.nightActors]?.image,
              lootArt: _extraImages[OculumLiteArena.lootArt]?.image,
              hubArt: _extraImages[OculumLiteArena.hubArt]?.image,
              faunaArt: _extraImages[OculumLiteArena.faunaArt]?.image,
              mechanicalChickenArt: {
                for (final entry
                    in OculumLiteArena.mechanicalChickenArts.entries)
                  entry.key: _extraImages[entry.value]?.image,
              },
              solarArt: _extraImages[OculumLiteArena.solarArt]?.image,
              infernalArt: _extraImages[OculumLiteArena.infernalArt]?.image,
              thirdArt: _extraImages[OculumLiteArena.thirdArt]?.image,
              thirdEncounters:
                  _extraImages[OculumLiteArena.thirdEncounters]?.image,
              duplicatorPoses: _dupPoses?.image,
              duplicatorHeads: _heads?.image,
              femininePoses: _femininePoses?.image,
              feminineHeads: _feminineHeads?.image,
              guestAppearances: widget.guestAppearances,
              weapons: _weapons,
              follow: fighter?.position,
              wholeArena: widget.wholeArena,
              followedFighterId: fighter?.id,
              showHiresSight: focus == null || fighter != null,
              showSecretRadar:
                  widget.showSecretRadar && (focus == null || fighter != null),
              hiddenSupportReveal: focus == null || fighter != null
                  ? _hiddenSupportReveal
                  : null,
              animationLead: widget.animationLead,
              openSceneLead: widget.openSceneLead,
              reduceOpenMotion: MediaQuery.disableAnimationsOf(context),
              skullAge: _skullAge,
              repaint: Listenable.merge([widget.view, _skullAge]),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, limits) => _viewport(limits));
}

bool _hasAuthoredBowPreview(
  LiteHero hero,
  LiteWeapon weapon,
  OculumLiteAppearance? appearance,
) =>
    _CoreHeroMotion.forHero(
      hero,
      weapon,
      appearance ?? oculumLiteDefaultAppearance(hero),
      0,
    ) ==
    _CoreHeroMotion.evasore;

/// Uses the gameplay renderer so clothing and equipped weapon match the run.
class OculumLiteHeroPreview extends StatefulWidget {
  const OculumLiteHeroPreview({
    super.key,
    required this.hero,
    required this.weapon,
    this.appearance,
    this.showClone = false,
  });

  final LiteHero hero;
  final LiteWeapon weapon;
  final OculumLiteAppearance? appearance;
  final bool showClone;

  bool get _authoredBow => _hasAuthoredBowPreview(hero, weapon, appearance);

  @override
  State<OculumLiteHeroPreview> createState() => _OculumLiteHeroPreviewState();
}

class _OculumLiteHeroPreviewState extends State<OculumLiteHeroPreview> {
  ImageStream? _toolStream;
  ImageStream? _figureStream;
  ImageInfo? _tool;
  ImageInfo? _figure;
  ImageStream? _headStream;
  ImageInfo? _head;
  late final _headListener = ImageStreamListener((frame, synchronous) {
    if (!mounted) {
      frame.dispose();
      return;
    }
    void accept() {
      _head?.dispose();
      _head = frame;
    }

    if (synchronous) {
      accept();
    } else {
      setState(accept);
    }
  }, onError: (_, _) {});
  late final _toolListener = ImageStreamListener(
    (frame, synchronous) => _update(frame, synchronous, true),
    onError: (_, _) {},
  );
  late final _figureListener = ImageStreamListener(
    (frame, synchronous) => _update(frame, synchronous, false),
    onError: (_, _) {},
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _subscribe();
  }

  @override
  void didUpdateWidget(OculumLiteHeroPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hero != widget.hero ||
        oldWidget.weapon != widget.weapon ||
        oldWidget._authoredBow != widget._authoredBow ||
        oldWidget.appearance?.inkFinish != widget.appearance?.inkFinish ||
        oldWidget.appearance?.usesFeminineAtlas !=
            widget.appearance?.usesFeminineAtlas) {
      _subscribe();
    }
  }

  void _subscribe() {
    final config = createLocalImageConfiguration(context);
    final feminine = widget.appearance?.usesFeminineAtlas == true;
    if (widget.hero == LiteHero.duplicatore) {
      final heads =
          (feminine
                  ? OculumLiteArena.feminineHeads
                  : OculumLiteArena.duplicatorHeads)
              .resolve(config);
      if (_headStream?.key != heads.key) {
        _headStream?.removeListener(_headListener);
        _head?.dispose();
        _head = null;
        _headStream = heads..addListener(_headListener);
      }
    }
    final tool = OculumLiteArena.weaponArt(widget.weapon)?.resolve(config);
    final body = (switch (widget.hero) {
      LiteHero.evasore when widget._authoredBow => _CoreHeroMotion.evasore.art,
      LiteHero.evasore => OculumLiteArena.evasorFrames,
      LiteHero.ashley => OculumLiteArena.ashleyFrames,
      LiteHero.scostubandito => OculumLiteArena.monsterArt,
      LiteHero.sentinella => OculumLiteArena.golemGait,
      LiteHero.granScostumato => OculumLiteArena.monsterArt,
      LiteHero.babyForestDemon =>
        _forestPosteaMotionArt[LiteEnemyKind.babyForestDemon]!,
      LiteHero.dronePostea => _forestPosteaMotionArt[LiteEnemyKind.dronePostea]!,
      LiteHero.ragnoSaldatore => OculumLiteArena.posteaGaits,
      LiteHero.pyrel when widget.weapon == LiteWeapon.scettro =>
        OculumLiteArena.rosterMotion,
      LiteHero.curatorePeste ||
      LiteHero.pyrel ||
      LiteHero.lithra ||
      LiteHero.luce ||
      LiteHero.ombra ||
      LiteHero.doppelganger ||
      LiteHero.rasvyr => OculumLiteArena.newActors,
      LiteHero.veyrth => OculumLiteArena.finalBossArt,
      LiteHero.cavaliereLunare ||
      LiteHero.slimeBlu ||
      LiteHero.vampiro ||
      LiteHero.reGoblin ||
      LiteHero.lupoDiVaitern ||
      LiteHero.gablyn => OculumLiteArena.nightActors,
      LiteHero.funerys => OculumLiteArena.cryptGaits,
      LiteHero.scostubanditoErrato ||
      LiteHero.scostubanditoVeteranoErrato => OculumLiteArena.erratoMotion,
      LiteHero.assassino =>
        _assassinTacticalLook(widget.appearance, widget.weapon)
            ? OculumLiteArena.assassinTacticalMotion
            : OculumLiteArena.assassinMotion,
      LiteHero.solrel => OculumLiteArena.bestiaryBodies[LiteEnemyKind.solrel]!,
      LiteHero.moscaCampana =>
        OculumLiteArena.bestiaryBodies[LiteEnemyKind.moscaCampana]!,
      LiteHero.armadilloCorazzato =>
        OculumLiteArena.bestiaryBodies[LiteEnemyKind.armadilloCorazzato]!,
      LiteHero.pustryth =>
        OculumLiteArena.bestiaryBodies[LiteEnemyKind.pustryth]!,
      LiteHero.pollo ||
      LiteHero.raganella ||
      LiteHero.pipistrello => OculumLiteArena.faunaArt,
      LiteHero.polloMeccanico =>
        OculumLiteArena.mechanicalChickenArts[widget.appearance?.inkFinish] ??
            OculumLiteArena.mechanicalChickenArts[LiteInkFinish.canonica]!,
      LiteHero.guardiaSolare ||
      LiteHero.eliteSolare => OculumLiteArena.solarGaits,
      LiteHero.guardianoSolare ||
      LiteHero.aberrazioneSolare => OculumLiteArena.solarArt,
      LiteHero.lusierTre => OculumLiteArena.lusierArt,
      LiteHero.fabbro when widget.weapon == LiteWeapon.guanti =>
        OculumLiteArena.smithFists,
      LiteHero.fabbro when widget.weapon == LiteWeapon.arco =>
        OculumLiteArena.smithBow,
      LiteHero.fabbro => OculumLiteArena.smithCombat,
      LiteHero.brigantePet => _briganteArmedArt,
      LiteHero.hires => _hiresArtwork,
      LiteHero.demoneMinore ||
      LiteHero.demoneIntermedio => OculumLiteArena.lesserDemons,
      LiteHero.demoneMaggiore when widget.weapon == LiteWeapon.doppieLame =>
        OculumLiteArena.demonBlades,
      LiteHero.demoneMaggiore => OculumLiteArena.demonGait,
      LiteHero.diavolo when widget.weapon == LiteWeapon.arco =>
        OculumLiteArena.devilBow,
      LiteHero.diavolo => OculumLiteArena.devilGait,
      LiteHero.aerovyr => OculumLiteArena.aerovyrGait,
      LiteHero.vesanybel || LiteHero.vedettaEiva => OculumLiteArena.thirdArt,
      LiteHero.pysciwarden => OculumLiteArena.pysciGait,
      LiteHero.duplicatore =>
        feminine
            ? OculumLiteArena.femininePoses
            : OculumLiteArena.duplicatorWeaponPoses,
    }).resolve(config);
    if (_toolStream?.key != tool?.key) {
      _toolStream?.removeListener(_toolListener);
      _tool?.dispose();
      _tool = null;
      _toolStream = tool?..addListener(_toolListener);
    }
    if (_figureStream?.key != body.key) {
      _figureStream?.removeListener(_figureListener);
      _figure?.dispose();
      _figure = null;
      _figureStream = body..addListener(_figureListener);
    }
  }

  void _update(ImageInfo frame, bool synchronous, bool tool) {
    if (!mounted) {
      frame.dispose();
      return;
    }
    void accept() {
      if (tool) {
        _tool?.dispose();
        _tool = frame;
      } else {
        _figure?.dispose();
        _figure = frame;
      }
    }

    if (synchronous) {
      accept();
    } else {
      setState(accept);
    }
  }

  @override
  void dispose() {
    _toolStream?.removeListener(_toolListener);
    _figureStream?.removeListener(_figureListener);
    _tool?.dispose();
    _figure?.dispose();
    _headStream?.removeListener(_headListener);
    _head?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1.45,
    child: CustomPaint(
      painter: _HeroPreviewPaint(
        widget.appearance ?? oculumLiteDefaultAppearance(widget.hero),
        widget.hero,
        widget.weapon,
        widget.showClone,
        _tool?.image,
        _figure?.image,
        _head?.image,
      ),
    ),
  );
}

const _ink = Color(0xff100d17);
const _sand = Color(0xffe6b976);
const _violet = Color(0xffa58bdf);
const _active = Color(0xff83dfbd);
const _ember = Color(0xffff9667);
const _isometricY = .79;

Offset _offset(math.Point<double> point) => Offset(point.x, point.y);

class _ArenaCamera {
  _ArenaCamera(
    this.size,
    LiteRun run, {
    math.Point<double>? follow,
    bool wholeArena = false,
  }) {
    if (wholeArena) {
      metresToPixels = math.min(
        size.width / run.width,
        size.height / (run.height * _isometricY),
      );
      center = Offset(run.width / 2, run.height / 2);
      return;
    }
    final target = _offset(follow ?? run.position);
    final compact = size.width < 580;
    final suspended = run.usesSuspendedFloor;
    final viewWidth = compact
        ? (suspended ? 17.5 : 16.5)
        : (suspended ? 32.0 : 30.0);
    final viewHeight = compact
        ? (suspended ? 28.0 : run.height)
        : (suspended ? 21.0 : 19.0);
    metresToPixels = math.max(
      size.width / viewWidth,
      size.height / (viewHeight * _isometricY),
    );
    final halfWidth = size.width / (2 * metresToPixels);
    final halfHeight = size.height / (2 * metresToPixels * _isometricY);
    center = Offset(
      _follow(target.dx, halfWidth, run.width.toDouble()),
      _follow(target.dy, halfHeight, run.height.toDouble()),
    );
  }

  final Size size;
  late final double metresToPixels;
  late final Offset center;

  Rect get visible => Rect.fromCenter(
    center: center,
    width: size.width / metresToPixels,
    height: size.height / (metresToPixels * _isometricY),
  );

  static double _follow(double target, double halfSpan, double limit) =>
      halfSpan * 2 >= limit
      ? limit / 2
      : target.clamp(halfSpan, limit - halfSpan).toDouble();

  math.Point<double> screenToWorld(Offset at) {
    final local = at - size.center(Offset.zero);
    return math.Point(
      center.dx + local.dx / metresToPixels,
      center.dy + local.dy / (metresToPixels * _isometricY),
    );
  }

  Offset worldToScreen(Offset at) {
    final local = at - center;
    return size.center(Offset.zero) +
        Offset(
          local.dx * metresToPixels,
          local.dy * metresToPixels * _isometricY,
        );
  }

  void apply(Canvas canvas) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(metresToPixels, metresToPixels * _isometricY);
    canvas.translate(-center.dx, -center.dy);
  }
}

class _Palette {
  const _Palette(this.ground, this.fleck, this.rubble, this.edge, this.light);
  final Color ground;
  final Color fleck;
  final Color rubble;
  final Color edge;
  final Color light;
}

const _camp = _Palette(
  Color(0xff332331),
  Color(0xff563846),
  Color(0xff624435),
  Color(0xff915f4d),
  Color(0xffb88a61),
);
const _forest = _Palette(
  Color(0xff263232),
  Color(0xff374f40),
  Color(0xff463c38),
  Color(0xff645b42),
  Color(0xff879461),
);
const _crypt = _Palette(
  Color(0xff282538),
  Color(0xff35314a),
  Color(0xff494257),
  Color(0xff65617b),
  Color(0xff817f96),
);
const _postea = _Palette(
  Color(0xff242a38),
  Color(0xff3c4c57),
  Color(0xff35434f),
  Color(0xff646976),
  Color(0xff79b4ad),
);

_Palette _palette(LiteBiome biome) => switch (biome) {
  LiteBiome.campo => _camp,
  LiteBiome.foresta => _forest,
  LiteBiome.dungeon => _crypt,
  LiteBiome.postea => _postea,
  LiteBiome.deserto => const _Palette(
    Color(0xff457289),
    Color(0xff81a6ba),
    Color(0xff253f57),
    Color(0xff87afc7),
    Color(0xffcee3e8),
  ),
  LiteBiome.orea => const _Palette(
    Color(0xff552743),
    Color(0xff9e506f),
    Color(0xff462540),
    Color(0xffa76898),
    Color(0xff7cddc7),
  ),
};

Float64List _floorTextureMatrix(ui.Image texture, double tileWidth) {
  final texel = tileWidth / texture.width;
  return Matrix4.diagonal3Values(texel, texel / _isometricY, 1).storage;
}

void _paintGroundTile(
  Canvas canvas,
  Rect room,
  ui.Image texture,
  double tileSpan, {
  TileMode wrap = TileMode.repeated,
}) {
  canvas.drawRect(
    room,
    Paint()
      ..shader = ui.ImageShader(
        texture,
        wrap,
        wrap,
        _floorTextureMatrix(texture, tileSpan),
        filterQuality: FilterQuality.medium,
      ),
  );
}

void _paintGroundCover(
  Canvas canvas,
  ui.Image texture,
  Rect source,
  Rect room,
  Paint paint,
) {
  final projected = Size(room.width, room.height * _isometricY);
  final crop = applyBoxFit(BoxFit.cover, source.size, projected).source;
  canvas.drawImageRect(
    texture,
    Alignment.center.inscribe(crop, source),
    room,
    paint,
  );
}

void _paintFloor(
  Canvas canvas,
  double width,
  double height,
  (int, int, LiteBiome) key,
  ui.Image? brush,
  ui.Image? scene, {
  ui.Image? groundTile,
  bool tiledMetal = false,
  bool tiledAtlas = false,
}) {
  final palette = _palette(key.$3);
  final random = math.Random(key.$1 ^ (key.$2 * 9176) ^ key.$3.index);
  final room = Rect.fromLTWH(0, 0, width, height);
  canvas.drawRect(room.inflate(.5), Paint()..color = _ink);
  canvas.drawRRect(
    RRect.fromRectAndRadius(room, const Radius.circular(.22)),
    Paint()..color = palette.ground,
  );
  canvas.save();
  canvas.clipRect(room);
  final biome = key.$3;
  final useAtlas =
      brush != null &&
      (tiledAtlas || biome != LiteBiome.deserto && biome != LiteBiome.orea);
  if (groundTile != null) {
    // Scale in world units. The camera compresses Y, so compensate here
    // to keep a painted slab's proportions in both large and small rooms.
    final tileSpan = biome == LiteBiome.foresta ? 17.0 : 15.0;
    _paintGroundTile(canvas, room, groundTile, tileSpan);
  } else if (scene != null && tiledMetal) {
    const tileSpan = 17.0;
    final matrix = _floorTextureMatrix(scene, tileSpan);
    canvas.drawRect(
      room,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..shader = ui.ImageShader(
          scene,
          TileMode.mirror,
          TileMode.mirror,
          matrix,
        ),
    );
  } else if (scene != null) {
    final size = Size(scene.width.toDouble(), scene.height.toDouble());
    _paintGroundCover(
      canvas,
      scene,
      Offset.zero & size,
      room,
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.drawRect(room, Paint()..color = const Color(0x32140e18));
  } else if (useAtlas) {
    _paintBrushedGround(canvas, brush, room, biome, tiled: tiledAtlas);
  }

  // Wide painted patches establish depth underneath readable silhouettes.
  for (var i = 0; i < 35; i++) {
    final x = random.nextDouble() * width;
    final y = random.nextDouble() * height;
    final length = .7 + random.nextDouble() * 4.1;
    _poly(
      canvas,
      [
        Offset(x - length, y + .3),
        Offset(x - length * .32, y - .38),
        Offset(x + length * .61, y - .31),
        Offset(x + length, y - .53),
        Offset(x + length * .28, y + .39),
        Offset(x - length * .8, y + .56),
      ],
      (i.isEven ? palette.fleck : _ink).withValues(
        alpha: tiledMetal
            ? .055
            : (groundTile != null || useAtlas || scene != null ? .10 : .24),
      ),
    );
  }
  if (groundTile == null && scene == null && !useAtlas) {
    switch (biome) {
      case LiteBiome.dungeon:
        _paving(canvas, width, height, palette, random);
      case LiteBiome.postea:
        _posteaFloor(canvas, width, height, palette);
      case LiteBiome.campo:
      case LiteBiome.foresta:
      case LiteBiome.deserto:
      case LiteBiome.orea:
        _land(
          canvas,
          width,
          height,
          palette,
          random,
          key.$3 == LiteBiome.foresta,
        );
    }
  }
  _rimDetails(canvas, room, key.$3, palette, random);
  final rim = Paint()
    ..color = palette.edge.withValues(alpha: .7)
    ..style = PaintingStyle.stroke
    ..strokeWidth = .085;
  canvas.drawRect(room.deflate(.12), rim);
  for (var i = 0; i * 1.5 < width; i++) {
    final x = i * 1.5;
    _edgeMarks(canvas, Offset(x, .45), palette, (i % 3) * .08);
    _edgeMarks(canvas, Offset(x + .65, height - .19), palette, .12);
  }
  for (var i = 0; i * 1.2 < height; i++) {
    final y = i * 1.2;
    _edgeMarks(canvas, Offset(.2, y), palette, .08);
    _edgeMarks(canvas, Offset(width - .3, y + .3), palette, .11);
  }
  canvas.restore();
}

void _paintBrushedGround(
  Canvas canvas,
  ui.Image atlas,
  Rect bounds,
  LiteBiome biome, {
  required bool tiled,
}) {
  final cellWidth = atlas.width / 2;
  final cellHeight = atlas.height / 2;
  final index = _terrainCell(biome);
  final source = Rect.fromLTWH(
    index % 2 * cellWidth + 2,
    index ~/ 2 * cellHeight + 2,
    cellWidth - 4,
    cellHeight - 4,
  );
  final sampling = Paint()..filterQuality = FilterQuality.medium;
  if (tiled) {
    // Reuse the ground in the centre of the painting. Its painted walls,
    // trees and corners do not describe the secret floor's collision.
    final interior = Rect.fromCenter(
      center: source.center,
      width: source.width * .62,
      height: source.height * .62,
    );
    const width = 10.5;
    final height = width * interior.height / (interior.width * _isometricY);
    final tile = Rect.fromLTWH(0, 0, width, height);
    for (var y = 0; y * height < bounds.height; y++) {
      for (var x = 0; x * width < bounds.width; x++) {
        canvas.save();
        canvas.translate(
          bounds.left + (x + (x.isOdd ? 1 : 0)) * width,
          bounds.top + (y + (y.isOdd ? 1 : 0)) * height,
        );
        canvas.scale(x.isOdd ? -1 : 1, y.isOdd ? -1 : 1);
        canvas.drawImageRect(atlas, interior, tile, sampling);
        canvas.restore();
      }
    }
  } else {
    _paintGroundCover(canvas, atlas, source, bounds, sampling);
  }
  canvas.drawRect(bounds, Paint()..color = const Color(0x29140e18));
}

int _terrainCell(LiteBiome biome) => switch (biome) {
  LiteBiome.campo => 0,
  LiteBiome.foresta => 1,
  LiteBiome.dungeon => 2,
  LiteBiome.postea => 3,
  LiteBiome.deserto => 2,
  LiteBiome.orea => 1,
};

void _posteaFloor(
  Canvas canvas,
  double width,
  double height,
  _Palette palette,
) {
  for (var y = 0.0; y < height; y += 2.2) {
    for (var x = -1.0; x < width; x += 3.7) {
      final left = x + ((y / 2.2).round().isEven ? 1.85 : 0);
      final g = Offset(left, y);
      _poly(
        canvas,
        [
          g + const Offset(.12, .06),
          g + const Offset(3.44, .12),
          g + const Offset(3.63, .43),
          g + const Offset(3.51, 2.02),
          g + const Offset(.43, 2.11),
          g + const Offset(.08, 1.74),
        ],
        palette.rubble,
        stroke: _ink,
        width: .094,
      );
      _poly(canvas, [
        g + const Offset(.18, .21),
        g + const Offset(3.33, .19),
        g + const Offset(2.95, .52),
        g + const Offset(1.75, .41),
        g + const Offset(.14, 1.18),
      ], palette.fleck.withValues(alpha: .70));
      _lines(
        canvas,
        [
          g + const Offset(.24, 1.61),
          g + const Offset(.55, 1.89),
          g + const Offset(1.43, 1.89),
          g + const Offset(1.67, 1.68),
          g + const Offset(2.29, 1.66),
        ],
        palette.light.withValues(alpha: .35),
        .044,
      );
      _dryBrush(
        canvas,
        g + const Offset(.69, .66),
        const Offset(.16, .06),
        const Offset(-.22, .29),
        _ink.withValues(alpha: .51),
        7,
        width: .045,
      );
      if (((left / 3.7).round() + (y / 2.2).round()) % 4 == 0) {
        _poly(
          canvas,
          [
            g + const Offset(1.60, .63),
            g + const Offset(2.90, .65),
            g + const Offset(3.12, 1.0),
            g + const Offset(2.89, 1.34),
            g + const Offset(1.60, 1.32),
          ],
          palette.ground,
          stroke: _ink,
          width: .061,
        );
        _dryBrush(
          canvas,
          g + const Offset(1.87, .72),
          const Offset(.13, -.004),
          const Offset(-.08, .52),
          const Color(0xff536e77),
          8,
          width: .048,
        );
      }
    }
  }
}

void _rimDetails(
  Canvas canvas,
  Rect room,
  LiteBiome biome,
  _Palette tone,
  math.Random random,
) {
  final groups = (room.width / 3).ceil();
  for (var index = 0; index < groups; index++) {
    final x = index * 3.1 + random.nextDouble() * 1.3;
    final top = Offset(x, .07 + random.nextDouble() * .20);
    final bottom = Offset(x + .23, room.bottom - .1);
    for (final side in [top, bottom]) {
      final lower = side == bottom;
      _actor(canvas, side, 1, lower ? -1 : 1, () {
        final tall = .68 + random.nextDouble() * .39;
        _poly(
          canvas,
          [
            const Offset(-1.08, -.24),
            const Offset(.79, -.27),
            Offset(.48, tall * .55),
            Offset(.23, tall * .38),
            Offset(-.08, tall),
            Offset(-.31, tall * .48),
            Offset(-.70, tall * .7),
          ],
          tone.rubble,
          stroke: _ink,
          width: .067,
        );
        _dryBrush(
          canvas,
          const Offset(-.71, .21),
          const Offset(.18, -.025),
          Offset(.145, tall * .37),
          tone.light.withValues(alpha: .39),
          6,
        );
        if (biome == LiteBiome.foresta) {
          _lines(
            canvas,
            [
              const Offset(-.49, -.29),
              const Offset(-.32, .29),
              Offset(-.63, tall * .92),
              Offset(-.98, tall * .96),
            ],
            _ink,
            .12,
          );
          _lines(
            canvas,
            [
              const Offset(-.33, .24),
              const Offset(.07, .37),
              Offset(.38, tall * .74),
            ],
            tone.edge,
            .074,
          );
        } else if (biome == LiteBiome.postea) {
          _lines(
            canvas,
            const [
              Offset(-.35, .16),
              Offset(-.11, .49),
              Offset(.15, .19),
              Offset(.49, .19),
            ],
            tone.light.withValues(alpha: .52),
            .057,
          );
        }
      });
    }
  }
}

void _paving(
  Canvas canvas,
  double width,
  double height,
  _Palette palette,
  math.Random random,
) {
  for (var y = 0; y * 1.33 < height; y++) {
    for (var x = -1; x * 2.14 < width; x++) {
      final px = x * 2.14 + (y.isOdd ? 1.07 : 0) + random.nextDouble() * .16;
      final py = y * 1.33 + random.nextDouble() * .08;
      final slab = [
        Offset(px, py + .09),
        Offset(px + .17, py),
        Offset(px + 1.97, py + .05),
        Offset(px + 2.11, py + .95),
        Offset(px + 1.93, py + 1.24),
        Offset(px + .17, py + 1.16),
      ];
      _poly(
        canvas,
        slab,
        Color.lerp(palette.ground, palette.fleck, random.nextDouble() * .62)!,
        stroke: _ink.withValues(alpha: .68),
        width: .047,
      );
      if ((x + y) % 4 == 0) {
        _lines(
          canvas,
          [
            Offset(px + 1.01, py + .08),
            Offset(px + .94, py + .35),
            Offset(px + 1.21, py + .52),
            Offset(px + 1.15, py + .79),
          ],
          palette.edge.withValues(alpha: .44),
          .034,
        );
        _dryBrush(
          canvas,
          Offset(px + .31, py + .5),
          const Offset(.083, .047),
          const Offset(.36, -.082),
          palette.edge.withValues(alpha: .49),
          4,
        );
      }
    }
  }
}

void _land(
  Canvas canvas,
  double width,
  double height,
  _Palette palette,
  math.Random random,
  bool forest,
) {
  for (var i = 0; i < 270; i++) {
    final x = random.nextDouble() * width;
    final y = random.nextDouble() * height;
    final length = .10 + random.nextDouble() * .48;
    final origin = Offset(x, y);
    _lines(
      canvas,
      [
        origin - Offset(length, -.14),
        origin + const Offset(.02, -.01),
        origin + Offset(length * .32, -.07),
      ],
      palette.fleck,
      forest ? .04 : .028,
    );
    if (i.isEven && forest) {
      _poly(canvas, [
        origin + const Offset(-.12, 0),
        origin + Offset(-length * .4, -.15),
        origin + const Offset(.05, -.11),
        origin + Offset(length * .5, -.17),
        origin + const Offset(.12, .03),
      ], palette.light.withValues(alpha: .35));
    }
    if (i % 9 == 0) {
      _dryBrush(
        canvas,
        origin + const Offset(-.16, .04),
        const Offset(.08, -.044),
        const Offset(.12, -.30),
        (forest ? palette.light : palette.edge).withValues(alpha: .40),
        5,
        width: .042,
      );
    }
  }
}

void _edgeMarks(Canvas canvas, Offset o, _Palette tone, double lift) {
  _poly(
    canvas,
    [
      o + const Offset(-.34, .08),
      o + Offset(-.15, -.36 - lift),
      o + Offset(.02, -.16 - lift),
      o + Offset(.31, -.33 - lift),
      o + const Offset(.44, .11),
    ],
    tone.rubble,
    stroke: _ink,
    width: .045,
  );
}

int? _thirdHeroSprite(LiteHero hero) => switch (hero) {
  LiteHero.vesanybel => 0,
  LiteHero.aerovyr => 2,
  LiteHero.vedettaEiva => 3,
  _ => null,
};

int? _thirdEnemySprite(LiteEnemyKind kind) => switch (kind) {
  LiteEnemyKind.funerys ||
  LiteEnemyKind.vegliante ||
  LiteEnemyKind.vesanybel => 0,
  LiteEnemyKind.sacrycrab ||
  LiteEnemyKind.gelycryn ||
  LiteEnemyKind.thalvyr => 1,
  LiteEnemyKind.lapysrieth ||
  LiteEnemyKind.nymboryth ||
  LiteEnemyKind.aerovyr => 2,
  _ => null,
};

void _paintThirdActor(
  Canvas canvas,
  ui.Image art,
  int index,
  double height,
  double time,
  double motion, {
  bool charging = false,
  double strike = 0,
  bool fallen = false,
  Color? shade,
  bool encounterAtlas = false,
}) {
  final columns = encounterAtlas ? 3 : 2;
  final cell = (art.width / columns).floorToDouble();
  final cellHeight = art.height / 2.0;
  final stride = math.sin(time * 11) * motion;
  final stretch = charging ? .93 : 1 + stride * .023;
  canvas.save();
  if (fallen) {
    canvas.rotate(1.23);
    canvas.scale(.64);
  } else {
    canvas.translate(strike * .65, -.07 * stride.abs());
  }
  final width = height * cell / cellHeight;
  canvas.scale(1 / stretch, stretch);
  final paint = Paint()..filterQuality = FilterQuality.medium;
  if (shade != null) {
    paint.colorFilter = ColorFilter.mode(
      shade.withValues(alpha: .39),
      BlendMode.srcATop,
    );
  }
  canvas.drawImageRect(
    art,
    Rect.fromLTWH(
      (index % columns) * cell,
      (index ~/ columns) * cellHeight,
      cell,
      cellHeight,
    ),
    Rect.fromLTWH(-width / 2, -height, width, height),
    paint,
  );
  canvas.restore();
}

void _paintChapterGround(
  Canvas canvas,
  LiteRun run,
  int panel,
  ui.Image? art, {
  ui.Image? groundTile,
}) {
  final room = Rect.fromLTWH(0, 0, run.width, run.height);
  final tone = switch (panel) {
    0 => const Color(0xff322c3d),
    1 => const Color(0xff22353a),
    2 => const Color(0xff303749),
    _ => const Color(0xff332c2b),
  };
  canvas.drawRect(room.inflate(.5), Paint()..color = _ink);
  canvas.drawRect(room, Paint()..color = tone);
  if (groundTile != null) {
    // Scenery plates are panoramas. Dedicated materials keep their world scale.
    const chapterTileSpan = 17.0;
    _paintGroundTile(
      canvas,
      room,
      groundTile,
      chapterTileSpan,
      wrap: TileMode.mirror,
    );
  } else if (art != null) {
    final w = art.width / 2;
    final h = art.height / 2;
    final source = Rect.fromLTWH(
      (panel % 2) * w,
      (panel ~/ 2) * h,
      w,
      h,
    ).deflate(1);
    _paintGroundCover(
      canvas,
      art,
      source,
      room,
      Paint()..filterQuality = FilterQuality.medium,
    );
  } else {
    return;
  }
  final wash = groundTile != null && panel == LiteThirdRegion.nuvole.index
      ? const Color(0x35261f31)
      : const Color(0x15140e18);
  canvas.drawRect(room, Paint()..color = wash);
}

void _powerWellPaint(
  Canvas canvas,
  Offset at, {
  required bool active,
  required bool used,
  required double time,
}) {
  final glow = used ? const Color(0xff66646c) : const Color(0xffafd9d6);
  _shadow(canvas, at, .89, .32);
  _poly(
    canvas,
    [
      at + const Offset(-.91, -.53),
      at + const Offset(.91, -.53),
      at + const Offset(.68, -.04),
      at + const Offset(-.67, -.04),
    ],
    const Color(0xff544650),
    stroke: _ink,
    width: .09,
  );
  _oval(
    canvas,
    at - const Offset(0, .54),
    1.83,
    .72,
    const Color(0xff282332),
    stroke: const Color(0xffae8f73),
    strokeWidth: .14,
  );
  _oval(
    canvas,
    at - const Offset(0, .53),
    1.39,
    .46,
    glow.withValues(alpha: .28),
  );
  if (used) return;
  final pulse = .18 + .15 * math.sin(time * 3);
  _oval(
    canvas,
    at - const Offset(0, .57),
    1.50,
    .54,
    glow.withValues(alpha: pulse),
  );
  _poly(
    canvas,
    [
      at + const Offset(0, -1.43),
      at + const Offset(.17, -1.09),
      at + const Offset(0, -.85),
      at + const Offset(-.17, -1.09),
    ],
    glow.withValues(alpha: active ? .96 : .56),
    stroke: _ink,
    width: .05,
  );
}

void _thirdAttackWarning(Canvas canvas, LiteEnemy enemy) {
  final begin = _offset(enemy.position);
  final end = _offset(enemy.attackTarget!);
  final circles = enemy.thirdGroundImpacts();
  final pigment = switch (enemy.kind) {
    LiteEnemyKind.vegliante ||
    LiteEnemyKind.vesanybel => const Color(0xffeeb77d),
    LiteEnemyKind.gelycryn => const Color(0xffa2e0dc),
    LiteEnemyKind.thalvyr => const Color(0xffa8e9ff),
    LiteEnemyKind.golemCarne => switch (enemy.livery) {
      LiteEnemyLivery.marmo => const Color(0xffd5c7bc),
      LiteEnemyLivery.natura => const Color(0xffbed282),
      _ => const Color(0xffe8a58a),
    },
    LiteEnemyKind.fayrek => const Color(0xffe19b69),
    LiteEnemyKind.mudBoar ||
    LiteEnemyKind.bipedMudBoar => const Color(0xffd4a776),
    _ => const Color(0xff9ed3ff),
  };
  final phase = (1 - enemy.windup).clamp(0.0, 1.0);
  final chilling = enemy.thirdGroundConditions.contains(LiteCondition.rallentamentoGelido);
  for (final circle in circles) {
    final center = _offset(circle.center);
    final radius = circle.radius;
    _oval(
      canvas,
      center,
      radius * 2,
      radius * 2,
      pigment.withValues(alpha: .15),
      stroke: pigment.withValues(alpha: phase),
      strokeWidth: .083,
    );
    _oval(
      canvas,
      center,
      radius * phase * 2,
      radius * phase * 2,
      Colors.transparent,
      stroke: pigment.withValues(alpha: .43),
      strokeWidth: .052,
    );
    if (chilling) {
      for (var index = 0; index < 6; index++) {
        final angle = index * math.pi / 3;
        final spoke = Offset(math.cos(angle), math.sin(angle)) * radius;
        _inkSlash(
          canvas,
          center + spoke * .77,
          center + spoke,
          pigment.withValues(alpha: .49 + phase * .38),
          .046,
        );
      }
    }
  }
  if (circles.isEmpty) {
    final forward = end - begin;
    if (forward.distance < .02) return;
    final aim = forward / forward.distance;
    final side = Offset(-aim.dy, aim.dx);
    for (final spread in enemy.thirdShotAngles) {
      final ray = (aim * math.cos(spread) + side * math.sin(spread)) * 10;
      _lines(
        canvas,
        [begin, begin + ray],
        pigment.withValues(alpha: phase),
        .076,
      );
    }
  }
}

class _HeroSprites {
  const _HeroSprites({
    this.monsters,
    this.banditGaits,
    this.postea,
    this.newActors,
    this.boss,
    this.nightActors,
    this.fauna,
    this.mechanical = const {},
    this.solar,
    this.solarMace,
    this.infernal,
    this.third,
    this.ashley,
    this.ashleyWalk,
    this.namedMotion = const {},
    this.briganteCivil,
    this.briganteArmed,
    this.brigantePistol,
    this.briganteSpin,
    this.briganteAir,
    this.coreMotion = const {},
    this.evasore,
    this.duplicatore,
    this.lusier,
    this.smith,
    this.smithFists,
    this.smithBow,
    this.hires,
    this.veyMotion,
    this.thirdMotion,
    this.devilGait,
    this.devilBow,
    this.devilBowGait,
    this.demonGait,
    this.demonBlades,
    this.golemGait,
    this.forestGait,
    this.lesserDemons,
    this.posteaGaits,
    this.aerovyrGait,
    this.pysciGait,
    this.solarGaits,
    this.rosterFinish,
    this.rosterMotion,
    this.rosterFallback,
    this.costruttoGait,
    this.funerysGait,
    this.assassinMotion,
    this.erratoMotion,
    this.assassinTacticalMotion,
    this.bestiary = const {},
  });

  final ui.Image? monsters, banditGaits;
  final ui.Image? postea;
  final ui.Image? newActors;
  final ui.Image? boss;
  final ui.Image? nightActors;
  final ui.Image? fauna;
  final Map<LiteInkFinish, ui.Image?> mechanical;
  final ui.Image? solar, solarMace, solarGaits, rosterFinish, rosterMotion;
  final ui.Image? infernal;
  final ui.Image? third, rosterFallback;
  final ui.Image? ashley, ashleyWalk;
  final Map<LiteHero, ui.Image?> namedMotion;
  final ui.Image? briganteCivil, briganteArmed, brigantePistol, briganteSpin, briganteAir;
  final Map<_CoreHeroMotion, ui.Image?> coreMotion;
  final ui.Image? evasore, duplicatore;
  final ui.Image? lusier;
  final ui.Image? smith, smithFists, smithBow, hires;
  final ui.Image? veyMotion;
  final ui.Image? thirdMotion, aerovyrGait, pysciGait, funerysGait;
  final ui.Image? costruttoGait;
  final Map<LiteEnemyKind, ui.Image?> bestiary;
  final ui.Image? assassinMotion, assassinTacticalMotion, erratoMotion;
  final ui.Image? devilGait, devilBow, devilBowGait;
  final ui.Image? demonGait,
      demonBlades,
      golemGait,
      forestGait,
      lesserDemons,
      posteaGaits;
}

class _ArenaPaint extends CustomPainter {
  _ArenaPaint(
    this.run,
    this.floor,
    this.appearance, {
    this.cover,
    this.heroFrames,
    this.ashleyFrames,
    this.evasoreFrames,
    this.props,
    this.monsters,
    this.banditGaits,
    this.baghestArt,
    this.dropImages = const {},
    this.resetCanonicalMotionRequests,
    this.requestCanonicalMotion,
    this.posteaMonsters,
    this.bossArt,
    this.archonArt,
    this.newActors,
    this.nightActors,
    this.lootArt,
    this.hubArt,
    this.faunaArt,
    this.mechanicalChickenArt = const {},
    this.solarArt,
    this.infernalArt,
    this.thirdArt,
    this.thirdEncounters,
    this.duplicatorPoses,
    this.duplicatorHeads,
    this.femininePoses,
    this.feminineHeads,
    required this.guestAppearances,
    required this.weapons,
    this.follow,
    this.wholeArena = false,
    this.followedFighterId,
    this.showSecretRadar = false,
    this.showHiresSight = false,
    this.hiddenSupportReveal,
    this.animationLead = 0,
    this.openSceneLead = 0,
    this.reduceOpenMotion = false,
    this.skullAge,
    super.repaint,
  });

  final LiteRun run;
  final ui.Picture Function(LiteRun) floor;
  final OculumLiteAppearance appearance;
  final ui.Image? cover;
  final ui.Image? heroFrames;
  final ui.Image? ashleyFrames;
  final ui.Image? evasoreFrames;
  final ui.Image? props;
  final ui.Image? monsters, banditGaits, baghestArt;
  final Map<AssetImage, ImageInfo> dropImages;
  final VoidCallback? resetCanonicalMotionRequests;
  final ValueChanged<AssetImage>? requestCanonicalMotion;
  final ui.Image? posteaMonsters;
  final ui.Image? bossArt;
  final ui.Image? archonArt;
  final ui.Image? newActors;
  final ui.Image? nightActors;
  final ui.Image? lootArt;
  final ui.Image? hubArt;
  final ui.Image? faunaArt;
  final Map<LiteInkFinish, ui.Image?> mechanicalChickenArt;
  final ui.Image? solarArt;
  final ui.Image? infernalArt;
  final ui.Image? thirdArt, thirdEncounters;
  final ui.Image? duplicatorPoses;
  final ui.Image? duplicatorHeads;
  final ui.Image? femininePoses;
  final ui.Image? feminineHeads;
  final Map<String, OculumLiteAppearance> guestAppearances;
  final Map<LiteWeapon, ui.Image> weapons;
  final math.Point<double>? follow;
  final bool wholeArena;
  final int? followedFighterId;
  final bool showSecretRadar;
  final bool showHiresSight;
  final _HiddenSupportReveal? hiddenSupportReveal;
  final double animationLead;
  final double openSceneLead;
  final bool reduceOpenMotion;
  final ValueNotifier<double>? skullAge;
  final _jobs = <(double, VoidCallback)>[];

  ui.Image? _merchantFacingAtlas(
    AssetImage art,
    LiteRestStation station,
    LiteCoopFighter? visitor,
  ) {
    if ((visitor != null && !visitor.connected) ||
        run.restStationNearby(visitor) != station) {
      return null;
    }
    return _eightCelInkAtlas(dropImages[art]?.image);
  }

  (ui.Image, LiteActorFacing)? _evasoreDirectionInk({
    required LiteHero hero,
    required LiteWeapon weapon,
    required OculumLiteAppearance look,
    required LiteStride stride,
    required LiteActorFacing facing,
    required double openAge,
    required bool neutral,
  }) {
    if (!neutral ||
        hero != LiteHero.evasore ||
        weapon != LiteWeapon.arco ||
        (openAge >= 0 && openAge < .52) ||
        !_hasDefaultAppearance(look, hero)) {
      return null;
    }
    if (stride.speed > .08) {
      final first = _eightCelInkAtlas(
        dropImages[OculumLiteArena.evasorStepA]?.image,
      );
      final second = _eightCelInkAtlas(
        dropImages[OculumLiteArena.evasorStepB]?.image,
      );
      if (first == null || second == null) return null;
      final distance = stride.walking == true ? 1.08 : _inkRunningFeet.strideMetres;
      final phase = _stridePhase(stride, distance, animationLead);
      return (math.sin(phase) < 0 ? second : first, facing);
    }
    final idle = _eightCelInkAtlas(
      dropImages[OculumLiteArena.evasorDirections]?.image,
    );
    return idle == null ? null : (idle, facing);
  }

  ui.Image? _megaPolloArtForPhase(int phase) {
    final asset = phase == 2
        ? OculumLiteArena.megaPolloFracturedArt
        : OculumLiteArena.megaPolloArmoredArt;
    return _eightCelInkAtlas(dropImages[asset]?.image);
  }

  ui.Image? _baghestDirectionalInk(LiteEnemy enemy) {
    if (enemy.kind != LiteEnemyKind.baghest || enemy.hp <= 0) return null;
    final facing = enemy.bossFacing;
    final isProfile = facing == LiteBossFacing.east ||
        facing == LiteBossFacing.west;
    final hasProfileMotion =
        dropImages[OculumLiteArena.baghestMotion]?.image != null;
    if (isProfile && hasProfileMotion &&
        (enemy.attacking || enemy.strikePose > 0 ||
            enemy.clashRemaining > 0 || enemy.stride.speed > .12)) {
      return null;
    }
    return _eightCelInkAtlas(
      dropImages[OculumLiteArena.baghestDirectionalArt]?.image,
    );
  }

  late final _heroSprites = _HeroSprites(
    monsters: monsters,
    banditGaits: banditGaits,
    postea: posteaMonsters,
    newActors: newActors,
    boss: bossArt,
    nightActors: nightActors,
    fauna: faunaArt,
    mechanical: mechanicalChickenArt,
    solar: solarArt,
    solarMace: dropImages[_solarGuardianMaceArt]?.image,
    solarGaits: dropImages[OculumLiteArena.solarGaits]?.image,
    rosterFinish: dropImages[OculumLiteArena.rosterFinish]?.image,
    rosterMotion: dropImages[OculumLiteArena.rosterMotion]?.image,
    rosterFallback: thirdEncounters,
    costruttoGait: dropImages[OculumLiteArena.costruttoMinoreMotion]?.image,
    infernal: infernalArt,
    third: thirdArt,
    ashley: run.hero == LiteHero.ashley ? heroFrames : ashleyFrames,
    ashleyWalk: dropImages[OculumLiteArena.ashleyWalk]?.image,
    briganteCivil: dropImages[_briganteCivilArt]?.image,
    briganteArmed: dropImages[_briganteArmedArt]?.image,
    brigantePistol: dropImages[_brigantePistolArt]?.image,
    briganteSpin: dropImages[_briganteSpinArt]?.image,
    briganteAir: dropImages[_briganteAirArt]?.image,
    namedMotion: {
      for (final entry in _namedHeroMotion.entries)
        entry.key: dropImages[entry.value]?.image,
    },
    coreMotion: {
      for (final motion in _CoreHeroMotion.values)
        motion: dropImages[motion.art]?.image,
    },
    evasore: evasoreFrames,
    duplicatore: dropImages[OculumLiteArena.duplicatorFrames]?.image,
    lusier: dropImages[OculumLiteArena.lusierArt]?.image,
    smith: dropImages[OculumLiteArena.smithCombat]?.image,
    smithFists: dropImages[OculumLiteArena.smithFists]?.image,
    smithBow: dropImages[OculumLiteArena.smithBow]?.image,
    hires: dropImages[_hiresArtwork]?.image,
    veyMotion: dropImages[OculumLiteArena.veyrthMotion]?.image,
    thirdMotion: dropImages[OculumLiteArena.thirdMotion]?.image,
    funerysGait: dropImages[OculumLiteArena.cryptGaits]?.image,
    assassinMotion: dropImages[OculumLiteArena.assassinMotion]?.image,
    erratoMotion: dropImages[OculumLiteArena.erratoMotion]?.image,
    assassinTacticalMotion:
        dropImages[OculumLiteArena.assassinTacticalMotion]?.image,
    bestiary: {
      for (final entry in OculumLiteArena.bestiaryBodies.entries)
        entry.key: dropImages[entry.value]?.image,
      for (final entry in _solarColossusArt.entries)
        entry.key: dropImages[entry.value]?.image,
      for (final entry in _forestPosteaMotionArt.entries)
        entry.key: dropImages[entry.value]?.image,
    },
    devilGait: dropImages[OculumLiteArena.devilGait]?.image,
    devilBow: dropImages[OculumLiteArena.devilBow]?.image,
    devilBowGait: dropImages[OculumLiteArena.devilBowGait]?.image,
    demonGait: dropImages[OculumLiteArena.demonGait]?.image,
    demonBlades: dropImages[OculumLiteArena.demonBlades]?.image,
    golemGait: dropImages[OculumLiteArena.golemGait]?.image,
    forestGait: dropImages[OculumLiteArena.forestGait]?.image,
    lesserDemons: dropImages[OculumLiteArena.lesserDemons]?.image,
    posteaGaits: dropImages[OculumLiteArena.posteaGaits]?.image,
    aerovyrGait: dropImages[OculumLiteArena.aerovyrGait]?.image,
    pysciGait: dropImages[OculumLiteArena.pysciGait]?.image,
  );

  ui.Image? _poses(OculumLiteAppearance look) =>
      look.usesFeminineAtlas ? femininePoses : duplicatorPoses;

  ui.Image? _heads(OculumLiteAppearance look) =>
      look.usesFeminineAtlas ? feminineHeads : duplicatorHeads;

  @override
  void paint(Canvas canvas, Size size) {
    // The paint traversal adds the missing atlases still on camera.
    resetCanonicalMotionRequests?.call();
    final camera = _ArenaCamera(
      size, run, follow: follow, wholeArena: wholeArena,
    );
    final visible = camera.visible.inflate(2.95);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = run.usesSuspendedFloor ? _suspendedVoid : _ink,
    );
    final surface = run.secretEnvironmentBiome ?? switch (run.thirdEncounter?.region) {
      LiteThirdRegion.oblio || LiteThirdRegion.sommerso => LiteBiome.dungeon,
      LiteThirdRegion.nuvole => LiteBiome.postea,
      null when run.realm == LiteRealm.postea => LiteBiome.postea,
      _ => (run.goblinCamp || run.inBanditEscape) ? LiteBiome.campo : run.biome,
    };
    final palette = _palette(surface);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    camera.apply(canvas);
    final terrain = floor(run);
    canvas.drawPicture(terrain);
    final hiresSight = showHiresSight
        ? run.hiresSightFor(followedFighterId ?? 0)
        : null;
    if (hiresSight != null) _paintHiresSight(canvas, hiresSight, visible);
    if (run.secretMaze case final maze?) {
      final viewer = run.coopFighters
          .where((fighter) => fighter.id == followedFighterId)
          .firstOrNull;
      _paintSecretMaze(
        canvas,
        maze,
        visible,
        palette,
        viewer?.position ?? run.position,
        hiresSight,
      );
    }
    hiddenSupportReveal?.paint(
      canvas,
      run,
      followedFighterId ?? 0,
      run.time + animationLead,
      reducedMotion: reduceOpenMotion,
    );
    _paintWingAtmosphere(canvas, run, visible, run.time + animationLead);
    _paintCloudWeatherTerrain(canvas, run, visible);
    _paintDesertEyeTerrain(canvas, run, visible);
    if (run.secretTerrainCue case final cue?) {
      final ground = Path();
      for (final slab in run.visibleSuspendedPlatforms) {
        ground.addRect(Rect.fromLTRB(slab.left, slab.top, slab.right, slab.bottom));
      }
      canvas.save();
      canvas.clipPath(ground);
      _paintSecretCue(canvas, cue, terrain: true);
      canvas.restore();
    }
    _paintDrownedRoomCurrents(canvas, run, visible, run.time + animationLead);
    _paintMotherNature(canvas, run.motherNatureCues, visible);
    if (run.bossFloorSkullSite case final site?
        when visible.inflate(4).contains(_offset(site))) {
      _paintBossFloorSkull(
        canvas,
        _offset(site),
        run.stageClear ? (skullAge?.value ?? double.infinity) : null,
        reduceOpenMotion,
      );
    }
    if (run.banditCannonTarget case final mark?) {
      _paintBanditFireMark(
        canvas,
        _offset(mark),
        run.banditCannonRadius,
        run.banditWardenWindup,
      );
    }
    for (final enemy in run.enemies) {
      if (enemy.chamberWarning case final cue?
          when visible.inflate(10).contains(_offset(cue.origin))) {
        _paintChamberWarning(canvas, run, enemy, cue);
      }
    }
    if (run.mapWaypoint case final pin? when visible.contains(_offset(pin))) {
      final at = _offset(pin);
      _oval(
        canvas,
        at,
        .70,
        .36,
        const Color(0x3269524b),
        stroke: const Color(0xffddb17a),
        strokeWidth: .046,
      );
    }
    if (run.showsBaghestAltar) {
      final altar = _offset(run.secretCachePosition);
      _oval(
        canvas,
        altar,
        .96,
        .55,
        const Color(0x557c2439),
        stroke: const Color(0xffc77078),
        strokeWidth: .055,
      );
    }
    if (run.campFork) {
      final fork = _offset(run.floorPoint(const math.Point(6.3, 11)));
      const hintColor = Color(0xffa78966);
      _lines(
        canvas,
        [
          fork,
          fork + const Offset(-.22, -.57),
          fork + const Offset(-.52, -.45),
        ],
        hintColor,
        .085,
      );
      _lines(
        canvas,
        [fork, fork + const Offset(.30, .59), fork + const Offset(.52, .40)],
        hintColor,
        .085,
      );
    }
    if (run.arenaEvent case final event?) _paintArenaEvent(canvas, event);
    for (final ground in run.groundShots) {
      final at = _offset(ground.position);
      if (visible.contains(at)) _paintGroundShot(canvas, at, ground);
    }
    for (final wave in run.stareyesWaves) {
      final until = wave.impactAt - run.time;
      if (until > .30 + 1e-9) continue;
      final opacity = (.70 + until / LiteStareyesWave.impactFade)
          .clamp(.10, .86);
      for (final point in wave.points) {
        final at = _offset(point);
        if (!visible.contains(at)) continue;
        if (!wave.resolved) {
          canvas.drawCircle(
            at,
            LiteStareyesWave.impactRadius,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = .032
              ..color = const Color(0xffc05770).withValues(alpha: .28),
          );
        }
        final star = Path();
        final radius = wave.resolved ? .23 : .12;
        for (var corner = 0; corner < 10; corner++) {
          final angle = corner * math.pi / 5 - math.pi / 2;
          final length = radius * (corner.isEven ? 1 : .40);
          final x = at.dx + math.cos(angle) * length;
          final y = at.dy + math.sin(angle) * length;
          if (corner == 0) {
            star.moveTo(x, y);
          } else {
            star.lineTo(x, y);
          }
        }
        canvas.drawPath(
          star..close(),
          Paint()..color = const Color(0xffff4768).withValues(alpha: opacity),
        );
      }
    }
    for (final impact in run.combatImpacts) {
      if (impact.target == LiteImpactTarget.assassinSlash) {
        if (!run.bushBlocksSight(follow ?? run.position, impact.position)) {
          _paintAssassinSweep(canvas, impact, run.time, nearSide: false);
        }
        continue;
      }
      if (impact.target != LiteImpactTarget.fissure || impact.end == null)
        continue;
      _paintFissure(canvas, terrain, impact, run.time);
    }
    if (!run.goblinCamp && run.hiddenTreasureRoute == null &&
        (run.secretRoomRevealed ||
            run.obstacles.any((wall) => wall.secretGate))) {
      final at = _offset(run.secretCachePosition);
      _oval(
        canvas,
        at,
        1.7,
        .9,
        const Color(0x5521192b),
        stroke: palette.edge.withValues(alpha: .72),
        strokeWidth: .035,
      );
      _lines(
        canvas,
        [
          at + const Offset(-.9, 0),
          at - const Offset(0, .66),
          at + const Offset(.9, 0),
          at + const Offset(0, .66),
          at + const Offset(-.9, 0),
        ],
        palette.edge.withValues(alpha: .68),
        .035,
      );
    }

    final time = run.time + animationLead;
    final playerImpacts = <int, LiteCombatImpact>{};
    final casts = <int, _ArtCastPose>{};
    for (final impact in run.combatImpacts) {
      if (impact.target == LiteImpactTarget.artCast ||
          impact.target == LiteImpactTarget.milestoneCast) {
        if (_artCastPose(impact, time) case final pose?) {
          casts[impact.subjectId] = pose;
        }
        continue;
      }
      if (_reactionAge(impact, time) == null) continue;
      if (impact.target == LiteImpactTarget.player) {
        playerImpacts[0] = impact;
      } else if (impact.target == LiteImpactTarget.ally) {
        playerImpacts[impact.subjectId] = impact;
      }
    }
    final pads = run.inBanditEscape || run.usesSuspendedFloor
        ? const <math.Point<double>>[]
        : run.dashPads;
    final local = follow ?? run.position;
    final localBush = run.bushAt(local);
    bool masked(math.Point<double> target) =>
        run.bushBlocksSight(local, target);
    final controlled = followedFighterId == null
        ? null
        : run.coopFighters
              .where((fighter) => fighter.id == followedFighterId)
              .firstOrNull;
    final quiet = controlled?.stride.walking ?? run.quietSteps;
    final spotting = run.spottingWarningRemaining(controlled);
    final veil = run.assassinVeilRemaining;
    final veiled = veil > 0;
    for (final (index, pad) in pads.indexed) {
      final at = _offset(pad);
      if (!visible.inflate(.55).contains(at)) continue;
      final power = ((1.15 - local.distanceTo(pad)) / 1.15).clamp(0.0, 1.0);
      _paintInkDashPadBase(canvas, at, surface);
      _paintDashSeal(canvas, at, index == 0 ? 1 : -1, power, time);
    }
    if (run.revivalEyePosition case final eye?
        when visible.contains(_offset(eye)) && !masked(eye)) {
      _paintRevivalEye(
        canvas,
        _offset(eye),
        time,
        spent: run.revivalEyeSpent || run.revivalEyeCharges <= 0,
        ready: run.revivalEyeCanAct,
      );
    }
    final jobs = _jobs..clear();
    if (dropImages[_clownHammerArt]?.image case final hammer?) {
      for (final fighter in <LiteCoopFighter?>[null, ...run.coopFighters]) {
        final center = fighter?.position ?? run.position;
        if (masked(center)) continue;
        final pose = run.clownHammerPose(fighter, animationLead);
        if (pose == null ||
            !visible.inflate(1.5).contains(_offset(pose.position))) {
          continue;
        }
        final at = _offset(pose.position);
        jobs.add((at.dy, () {
          _paintClownHammer(canvas, at, pose.angle, pose.swing, hammer);
        }));
      }
    }
    if (dropImages[_briganteDaggerArt]?.image case final knife?) {
      for (final dagger in run.briganteDaggers) {
        final at = _offset(dagger.position);
        if (!masked(dagger.position) && visible.inflate(.8).contains(at)) {
          jobs.add((at.dy, () => _paintBriganteDagger(canvas, knife, dagger, time)));
        }
      }
    }
    if (dropImages[_briganteOrbitArt]?.image case final blade?) {
      for (final fighter in <LiteCoopFighter?>[null, ...run.coopFighters]) {
        final center = fighter?.position ?? run.position;
        if (masked(center)) continue;
        if (run.briganteSwordOrbit(fighter) case (final point, final angle)) {
          final at = _offset(point);
          if (!visible.inflate(1.4).contains(at)) continue;
          final idleAge = run.idleSceneAge(fighter?.id ?? 0) ?? 0;
          jobs.add((at.dy, () => _paintBriganteSword(canvas, at, angle, idleAge, blade)));
        }
      }
    }
    if (run.vampireCoffinPosition case final coffin?
        when visible.inflate(1.5).contains(_offset(coffin)) &&
            !masked(coffin)) {
      final at = _offset(coffin);
      jobs.add((
        at.dy,
        () {
          _paintVampireCoffin(
            canvas,
            at,
            time,
            opened: run.vampireCoffinOpened,
            ready: run.canOpenVampireCoffin(controlled),
          );
        },
      ));
    }
    if (run.wildPetEncounter case final pet?
        when visible.inflate(1.5).contains(_offset(pet.position)) &&
            !masked(pet.position)) {
      final kind = pet.species.sprite;
      if (_heroSprites.bestiary[kind] case final atlas?) {
        final at = _offset(pet.position);
        final ready = run.canRecruitWildPet(controlled);
        final side = local.x < pet.position.x ? -1.0 : 1.0;
        jobs.add((
          at.dy,
          () {
            _shadow(canvas, at, .43, .18, alpha: .36);
            if (ready) {
              canvas.drawOval(
                Rect.fromCenter(center: at, width: 1.27, height: .37),
                Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = .024
                  ..color = const Color(0xffa99a6b)
                      .withValues(alpha: .78 + .14 * math.sin(time * 5)),
              );
            }
            _actor(canvas, at, side * .72, .72, () {
              _paintBestiaryBody(
                canvas,
                atlas,
                kind,
                null,
                time,
                animationLead,
                fallen: false,
                dashing: false,
                striking: false,
                quiet: true,
                watching: ready,
              );
            });
          },
        ));
      }
    }
    for (final prop in run.looseProps) {
      final at = _offset(prop.position);
      if (visible.contains(at) && !masked(prop.position)) {
        jobs.add((at.dy, () => _paintLooseProp(canvas, at, prop.kind)));
      }
    }
    final chestArt = dropImages[OculumLiteArena.treasureChest]?.image;
    final stoneChest = run.thirdEncounter?.region == LiteThirdRegion.nuvole;
    for (final plate in run.hiddenTreasurePlates) {
      if (visible.inflate(.9).contains(_offset(plate.position))) {
        _paintHiddenTreasurePlate(canvas, plate);
      }
    }
    final floorTraps = run.floorTraps;
    final visibleTraps = hiresSight == null
        ? floorTraps
        : {
            for (final trap in floorTraps) trap.position: trap,
            for (final trap in hiresSight.traps) trap.position: trap,
          }.values;
    for (final trap in visibleTraps) {
      if (visible.inflate(trap.radius).contains(_offset(trap.position))) {
        _paintSuspendedTrap(canvas, trap, time);
      }
    }
    if (run.fieldEvent case final event?
        when dropImages[_fieldEventArt]?.image != null) {
      _appendFieldActors(
        event,
        dropImages[_fieldEventArt]!.image,
        visible,
        canvas,
        jobs,
        masked,
      );
    }
    for (final chest in run.floorChests) {
      final at = _offset(chest.position);
      if (chest.state == LiteFloorChestState.awakened ||
          !visible.inflate(.9).contains(at) ||
          masked(chest.position)) {
        continue;
      }
      jobs.add((
        at.dy,
        () => _paintSuspendedChest(
          canvas,
          at,
          chest,
          chestArt,
          stone: stoneChest,
        ),
      ));
    }
    final concealed = localBush != null;
    final activeCloudShelters = run.cloudWeatherPhase == LiteCloudWeatherPhase.quiet
        ? const <int>{}
        : {for (final shelter in run.cloudWeatherShelters) shelter.id};
    for (final bush in run.concealmentBushes) {
      final at = _offset(bush.center);
      if (!visible.inflate(bush.radiusX).contains(at)) continue;
      _paintBush(canvas, bush);
      jobs.add((
        at.dy + bush.radiusY * .74,
        () {
          _paintBush(canvas, bush, foreground: true);
          if (activeCloudShelters.contains(bush.id)) {
            _paintCloudShelterSignal(canvas, bush);
          }
        },
      ));
    }
    for (final obstacle in run.obstacles) {
      final rect = Rect.fromLTWH(
        obstacle.left,
        obstacle.top,
        obstacle.width,
        obstacle.height,
      );
      if (!visible.overlaps(rect)) continue;
      if (obstacle.secretRosterCoverOwner != null) {
        _shadow(canvas, rect.center, rect.width * .58, rect.height * .62);
        jobs.add((rect.bottom, () => _paintSecretWovenCover(canvas, rect)));
        continue;
      }
      if (obstacle.dashGap) {
        _paintInkDashGap(canvas, rect, surface);
        continue;
      }
      if (run.usesExplorableFloor &&
          obstacle.fixedMap &&
          rect.longestSide > rect.shortestSide * 3.0 &&
          rect.longestSide > 1.60 &&
          cover != null) {
        _queueExplorationWall(canvas, jobs, cover!, rect, surface);
        continue;
      }
      _shadow(
        canvas,
        rect.center + const Offset(.24, .19),
        rect.width * .61,
        rect.height * .66,
        alpha: .52,
      );
      if (dropImages[OculumLiteArena.shopAmphora]?.image case final jar?
          when obstacle.amphoraObser != null) {
        jobs.add((
          rect.bottom,
          () {
            const height = .94;
            final width = height * jar.width / jar.height;
            canvas.drawImageRect(
              jar,
              Rect.fromLTWH(0, 0, jar.width.toDouble(), jar.height.toDouble()),
              Rect.fromLTWH(
                rect.center.dx - width / 2,
                rect.bottom - height,
                width,
                height,
              ),
              Paint()..filterQuality = FilterQuality.medium,
            );
          },
        ));
        continue;
      }
      _paintInkCoverContact(canvas, rect, obstacle, surface);
      jobs.add((
        rect.bottom,
        () {
          final atlas = cover;
          if (obstacle.secretGate) {
            _obstacle(canvas, rect, surface, palette);
            final c = rect.center;
            _lines(
              canvas,
              [
                c + const Offset(-.17, -.40),
                c + const Offset(.19, -.25),
                c + const Offset(.05, -.03),
                c + const Offset(.37, .24),
              ],
              _ink,
              .09,
            );
            _lines(
              canvas,
              [
                c + const Offset(-.17, -.40),
                c + const Offset(.19, -.25),
                c + const Offset(.05, -.03),
                c + const Offset(.37, .24),
              ],
              palette.edge.withValues(alpha: .86),
              .029,
            );
          } else if (atlas == null) {
            _obstacle(canvas, rect, surface, palette);
          } else {
            _illustratedCover(canvas, atlas, rect, surface);
          }
        },
      ));
    }

    if (run.solarStairs case final stairs?) {
      final at = _offset(stairs);
      _solarStairPaint(canvas, at, time);
    }
    if (run.hasPowerWell && visible.contains(_offset(run.powerWellPosition))) {
      _powerWellPaint(
        canvas,
        _offset(run.powerWellPosition),
        active: run.canClaimPowerWell,
        used: run.powerWellClaimed,
        time: time,
      );
    }
    final objects = props;
    final portal = _offset(run.portalPosition);
    final rushGate = _offset(run.bossRushGate);
    if (run.hasBossRushGate && visible.contains(rushGate)) {
      _paintBossRushMarker(canvas, rushGate, time, sealed: false);
    }
    final merchant = _offset(run.shopPosition);
    final portalOpen = run.inBanditEscape
        ? run.banditEscapeExit
        : run.stageClear;
    if (visible.contains(portal)) {
      if (objects != null) {
        _arenaProp(canvas, objects, 1, portal, 2.65, portalOpen);
      } else {
        _portal(canvas, portal, active: portalOpen, time: time);
      }
      if (run.bossRushActive) {
        _paintBossRushMarker(canvas, portal, time, sealed: true);
      }
    }
    if (!run.restHub &&
        (!run.usesExplorableFloor || run.stageClear) &&
        !run.inSolarDungeon &&
        !run.inActTwo &&
        !run.inThirdAct &&
        visible.contains(merchant)) {
      jobs.add((
        merchant.dy,
        () {
          final goblin = (run.seed + run.stage).isOdd;
          final directionArt = (local - run.shopPosition).magnitude < 2 &&
                  run.canActAsFighter(controlled)
              ? _eightCelInkAtlas(dropImages[goblin
                      ? OculumLiteArena.merchantGoblinDirections
                      : OculumLiteArena.merchantArmorerDirections]?.image)
              : null;
          if (directionArt != null) {
            _paintStandingMerchant(
              canvas,
              null,
              merchant,
              _offset(local),
              time,
              height: goblin ? 1.88 : 2.48,
              directional: directionArt,
            );
          } else if (objects != null) {
            _arenaProp(canvas, objects, 0, merchant, 2.85, run.stageClear);
          } else {
            _merchant(canvas, merchant, active: run.stageClear, time: time);
          }
        },
      ));
    }
    for (final door in run.posteaOrganizationDoorMarkers) {
      final at = _offset(door);
      if (!visible.contains(at)) continue;
      jobs.add((at.dy, () => _paintPosteaHatch(canvas, at)));
    }
    for (final terminal in run.posteaOrganizationTerminals) {
      final at = _offset(terminal.position);
      if (!visible.contains(at)) continue;
      jobs.add((at.dy, () => _paintPosteaConsole(canvas, at, terminal)));
    }
    if (run.restHub || run.usesExplorableFloor) {
      void stationLabel(Offset at, String name) {
        final label = TextPainter(
          text: TextSpan(
            text: name,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: .39,
              fontWeight: FontWeight.bold,
              color: Color(0xffffe7b5),
              shadows: [Shadow(blurRadius: .12, color: Color(0xff171218))],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        label.paint(canvas, at - Offset(label.width / 2, -.08));
        label.dispose();
      }

      const stations = [
        LiteRestStation.tavern,
        LiteRestStation.forge,
        LiteRestStation.seer,
      ];
      final booths = run.restStations;
      for (final (index, station) in stations.indexed) {
        if (!booths.contains(station)) continue;
        final at = _offset(run.restStationPoint(station));
        if (!visible.contains(at)) continue;
        jobs.add((
          at.dy,
          () {
            _shadow(canvas, at, .72, .22);
            if (hubArt case final art?) {
              _paintRestStation(
                canvas,
                art,
                index,
                at,
                time,
                _offset(local),
                forge: dropImages[OculumLiteArena.forgeMotion]?.image,
                smithPresent: !run.partyHasSmith,
              );
            }
            stationLabel(at, run.restStationName(station));
          },
        ));
      }
      if (booths.contains(LiteRestStation.relics)) {
        final at = _offset(run.restStationPoint(LiteRestStation.relics));
        if (visible.contains(at)) {
          jobs.add((at.dy, () {
            if (dropImages[OculumLiteArena.merchantRelicsMotion]?.image
                case final atlas?) {
              _paintStandingMerchant(
                canvas,
                atlas,
                at,
                _offset(local),
                time,
                height: 2.58,
              );
            } else {
              _merchant(canvas, at, active: true, time: time);
            }
            stationLabel(at, run.restStationName(LiteRestStation.relics));
          }));
        }
      }
      final trader = _offset(run.restStationPoint(LiteRestStation.merchant));
      if (booths.contains(LiteRestStation.merchant) &&
          visible.contains(trader)) {
        jobs.add((
          trader.dy,
          () {
            final goblin = run.hubGoblin;
            final portrait = goblin
                ? OculumLiteArena.merchantGoblin
                : OculumLiteArena.merchantArmorer;
            final greeting = dropImages[portrait]?.image;
            final facingArt = _merchantFacingAtlas(
              goblin
                  ? OculumLiteArena.merchantGoblinDirections
                  : OculumLiteArena.merchantArmorerDirections,
              LiteRestStation.merchant,
              controlled,
            );
            if (greeting != null || facingArt != null) {
              _paintStandingMerchant(
                canvas,
                greeting,
                trader,
                _offset(local),
                time,
                height: goblin ? 1.88 : 2.48,
                swatsFlies: goblin,
                directional: facingArt,
              );
            } else if (objects != null) {
              _arenaProp(canvas, objects, 0, trader, 2.6, true);
            } else {
              _merchant(canvas, trader, active: true, time: time);
            }
            stationLabel(trader, LiteRestStation.merchant.label);
          },
        ));
      }
      if (run.bountyHunterPosition case final seller?) {
        final at = _offset(seller);
        if (visible.contains(at)) {
          jobs.add((at.dy, () {
            _shadow(canvas, at, .54, .20);
            _actor(canvas, at, _offset(local).dx < at.dx ? -1 : 1, .94, () {
              final look = oculumLiteDefaultAppearance(LiteHero.assassino);
              _hero(canvas, look, LiteWeapon.guanti, time,
                hero: LiteHero.assassino, sprites: _heroSprites,
                poseArt: _poses(look), heads: _heads(look));
            });
            stationLabel(at, LiteBountyContract.vendorLabel);
          }));
        }
      }
      if (run.rarePetVendorPosition case final seller?) {
        final at = _offset(seller);
        if (visible.contains(at)) {
          jobs.add((at.dy, () {
            _shadow(canvas, at, .55, .19);
            if (dropImages[_briganteCivilArt]?.image case final atlas?) {
              _actor(canvas, at, _offset(local).dx < at.dx ? -1 : 1, 1, () {
                _briganteCel(canvas, atlas, 0, _briganteCivilHeight);
              });
            } else {
              _merchant(canvas, at, active: true, time: time);
            }
            stationLabel(at, LiteRarePetVendor.label);
          }));
        }
      }
      if (run.petTraderPosition case final trader? when monsters != null) {
        final at = _offset(trader);
        if (visible.contains(at)) {
          _shadow(canvas, at, .52, .20);
          _actor(canvas, at, _offset(local).dx < at.dx ? -1 : 1, 1, () {
            _paintMonster(
              canvas,
              monsters!,
              LiteEnemyKind.scostubandito,
              0,
              LiteStride(),
              time,
              animationLead,
              fallen: false,
              hitFlash: 0,
              banditGaits: banditGaits,
            );
          });
          stationLabel(at, 'Bandito dei pet');
        }
      }
      final teacher = _offset(run.restStationPoint(LiteRestStation.art));
      if (booths.contains(LiteRestStation.art) && visible.contains(teacher)) {
        jobs.add((
          teacher.dy,
          () {
            final devil = run.devilArtTutor;
            final motion = devil
                ? OculumLiteArena.devilTutorMotion
                : OculumLiteArena.artTutorMotion;
            final portrait = devil
                ? OculumLiteArena.devilTutor
                : OculumLiteArena.artTutor;
            final height = devil ? 2.60 : 2.48;
            final greeting = dropImages[motion]?.image;
            final facingArt = devil
                ? null
                : _merchantFacingAtlas(
                    OculumLiteArena.artTutorDirections,
                    LiteRestStation.art,
                    controlled,
                  );
            if (greeting != null || facingArt != null) {
              _paintStandingMerchant(
                canvas,
                greeting,
                teacher,
                _offset(local),
                time,
                height: height,
                directional: facingArt,
              );
            } else if (dropImages[portrait]?.image case final image?) {
              final width = (height - .1) * image.width / image.height;
              _shadow(canvas, teacher, .58, .21);
              canvas.drawImageRect(
                image,
                Rect.fromLTWH(
                  0,
                  0,
                  image.width.toDouble(),
                  image.height.toDouble(),
                ),
                Rect.fromLTWH(
                  teacher.dx - width / 2,
                  teacher.dy - height + .1,
                  width,
                  height - .1,
                ),
                Paint()..filterQuality = FilterQuality.medium,
              );
            }
            stationLabel(teacher, run.restStationName(LiteRestStation.art));
          },
        ));
      }
    }
    if (run.reysercthPosition case final station?) {
      final at = _offset(station);
      if (visible.inflate(1.2).contains(at)) {
        jobs.add((at.dy, () {
          _paintResertchWorkshop(canvas, at, time);
          final label = TextPainter(
            text: const TextSpan(
              text: liteResertchName,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: .37,
                fontWeight: FontWeight.w700,
                color: Color(0xffe5ebdf),
                shadows: [Shadow(blurRadius: .12, color: Color(0xff171218))],
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          label.paint(canvas, at + Offset(-label.width / 2, -1.82));
          label.dispose();
        }));
      }
    }
    if (run.vampirePosition case final worldPoint?) {
      final at = _offset(worldPoint);
      final row = _nightHeroRow(LiteHero.vampiro, false);
      if (visible.contains(at) && nightActors != null && row != null) {
        _shadow(canvas, at, .61, .21);
        _actor(canvas, at, _offset(local).dx < at.dx ? -1 : 1, 1, () {
          _newActor(canvas, nightActors!, row, 0, height: 2.46);
        }, pigment: _emberLivery);
        final text = TextPainter(
          text: const TextSpan(
            text: 'Vampiro',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: .37,
              fontWeight: FontWeight.bold,
              color: Color(0xfff4d0a8),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        text.paint(canvas, at + Offset(-text.width / 2, .12));
        text.dispose();
      }
    }
    final rest = _offset(run.restPosition);
    if (run.hasRest && visible.contains(rest)) {
      final ready = run.stageClear && !(controlled?.restUsed ?? run.restUsed);
      _restShrine(canvas, rest, ready, time, art: dropImages[_restBasinArt]?.image);
    }
    for (final item in run.loot) {
      if (visible.contains(_offset(item.position))) {
        _loot(
          canvas,
          item,
          time,
          item.weapon == null ? null : weapons[item.weapon],
          objects,
          lootArt,
          dropImages[OculumLiteArena.dropIcon(item)]?.image,
        );
      }
    }
    for (final drop in run.inventoryDrops) {
      final at = _offset(drop.position);
      if (!visible.contains(at)) continue;
      if (drop.fusion case final pair?) {
        for (final (blade, side) in [(pair.primary, -.37), (pair.secondary, .37)]) {
          final item = LiteLoot(
            drop.position + math.Point(side, side * .27),
            LiteLootKind.weapon,
            1,
            weapon: blade,
          );
          _loot(
            canvas,
            item,
            time,
            weapons[blade],
            objects,
            lootArt,
            dropImages[OculumLiteArena.dropIcon(item)]?.image,
          );
        }
      } else if (drop.visibleLoot case final item?) {
        _loot(
          canvas,
          item,
          time,
          weapons[item.weapon],
          objects,
          lootArt,
          dropImages[OculumLiteArena.dropIcon(item)]?.image,
        );
      } else if (drop.item.artwork case final artwork?
          when dropImages[AssetImage(artwork)]?.image != null) {
        final image = dropImages[AssetImage(artwork)]!.image;
        _paintItemTexture(canvas, image, at - const Offset(0, .27), 1.16);
      } else {
        _actor(canvas, at - const Offset(0, .30), 1, 1, () {
          final relic = drop.item.kind == LiteInventoryKind.relic;
          final paint = Paint()..color = _ink;
          canvas.drawCircle(Offset.zero, .28, paint);
          paint.color = relic
              ? const Color(0xff9fecff)
              : const Color(0xffffd6a0);
          canvas.drawCircle(Offset.zero, .21, paint);
          paint
            ..color = _ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = .045;
          canvas.drawCircle(Offset.zero, .125, paint);
        });
      }
    }

    for (final trace in run.burstTraces) {
      _paintBurstTrace(canvas, trace, time, visible);
    }

    for (final rescue in run.briganteTrapRescues) {
      if (!masked(rescue.brigantePosition) && !masked(rescue.allyPosition)) {
        _paintBriganteTrapRescue(canvas, rescue, visible);
      }
    }
    for (final wave in run.briganteGuardWaves) {
      if (!masked(wave.origin)) _paintBriganteGuardWave(canvas, wave);
    }
    for (final origin in run.emberOrbit()) {
      _paintEmberSentinel(canvas, _offset(origin), time);
    }
    for (final fighter in run.coopFighters) {
      if (!fighter.connected) continue;
      for (final origin in run.emberOrbit(fighter)) {
        _paintEmberSentinel(canvas, _offset(origin), time);
      }
    }
    final player = _offset(run.position);
    final hostGhost = run.ghostStatus();
    final aiming = _offset(run.aim);
    final weaponAim = _offset(run.weaponAim);
    _paintWeaponArtPulse(
      canvas,
      player,
      weaponAim,
      run.techniqueWeapon(),
      run.weaponArtCooldown,
      rank: run.supply.forgeRank(run.techniqueWeapon()),
    );
    final facing = weaponAim.dx >= 0 ? 1.0 : -1.0;
    final bossIsTangible = run.finalBossTangible;
    final beam = run.activeBeam;
    if (beam != null) _paintBeamFloor(canvas, beam);
    if (faunaArt case final art?) {
      for (final animal in run.fauna) {
        final species = LiteAnimal.forCreature(animal.kind);
        final at = _offset(animal.position);
        if (species == null ||
            !visible.contains(at) ||
            masked(animal.position)) {
          continue;
        }
        _shadow(canvas, at, .46, .17);
        if (animal.hp > 0) _paintTimedConditions(canvas, at, animal.conditions);
        if (run.faunaAggressiveFor(controlled)) {
          _oval(
            canvas,
            at,
            .78,
            .31,
            const Color(0x49ce6547),
            stroke: const Color(0xffce6547),
            strokeWidth: .04,
          );
        }
        jobs.add((
          at.dy,
          () {
            final dx = animal.attackTarget?.x ?? player.dx;
            final face = dx >= at.dx ? 1.0 : -1.0;
            final defense = animal.guardVisual;
            _actor(canvas, at, face, _guardCompression(defense), () {
              _animalSprite(
                canvas,
                art,
                species,
                animal.stride,
                animationLead,
                animal.attacking || animal.strikePose > 0,
                animal.hitFlash > 0,
              );
            });
            if (defense != null) _paintBlockGuard(canvas, at, defense, scale: .54);
          },
        ));
      }
    }
    final falling = <LiteEnemy, LiteCombatImpact>{
      for (final impact in run.defeats)
        ?impact.fallenEnemy: impact,
    };
    final neutralCreatures = run.fauna
        .where(
          (animal) =>
              animal.kind == LiteEnemyKind.lupoLunare ||
              animal.kind == LiteEnemyKind.orbryx ||
              animal.kind == LiteEnemyKind.gambio ||
              animal.kind.fordBoar ||
              animal.kind.armoredArmadillo,
        )
        .toSet();
    for (final field in run.divoramituFields) {
      if (visible
          .inflate(LiteDivoramituField.radius)
          .contains(_offset(field.center))) {
        _paintDivoramituField(canvas, field, time);
      }
    }
    final captured = <LiteEnemy, LiteClone>{
      for (final ally in run.clones)
        if (ally.capturedMonster case final creature?) creature.visualActor(ally): ally,
    };
    final defeatedIds = falling.keys.map((enemy) => enemy.id).toSet();
    for (final enemy in [
      ...run.visibleFightBodies.where((enemy) => !defeatedIds.contains(enemy.id)),
      ...neutralCreatures.where((enemy) => !defeatedIds.contains(enemy.id)),
      ...falling.keys,
      ...captured.keys,
    ]) {
      final follower = captured[enemy];
      final flight = falling[enemy];
      final clockStopped = run.pocketWatchActive && !neutralCreatures.contains(enemy) && flight == null;
      final displayedTime = clockStopped ? run.pocketWatchEnemyTime : time;
      final phase = flight == null
          ? 0.0
          : ((time - flight.time) / .53).clamp(0.0, 1.0);
      final ground = flight == null
          ? enemy.position
          : flight.position +
                (flight.end! - flight.position) *
                    (1 - math.pow(1 - phase, 2).toDouble());
      final at = _offset(ground);
      final occupiedBush = run.bushAt(ground);
      if (occupiedBush != null && occupiedBush != localBush) continue;
      final onCamera = visible.contains(at) && !masked(ground);
      final visionGuard = enemy.guard;
      if (onCamera &&
          enemy.hp > 0 &&
          visionGuard != null &&
          visionGuard.mode != LiteGuardMode.allerta &&
          enemy.position.distanceTo(local) <= 9) {
        _paintVisionFan(
          canvas,
          at,
          run.guardVisionOutline(enemy, quiet: quiet),
        );
      }
      final target = enemy.attackTarget;
      if (enemy.burrow case final track?) {
        _burrowWarning(canvas, enemy, track);
        if (!track.exposed && enemy.hp > 0) continue;
      }
      final archon = enemy.kind == LiteEnemyKind.arconte;
      final secretId = flight?.secretId ??
          follower?.capturedMonster?.secretId ??
          run.secretEnemyId(enemy);
      final secretAtlas = _secretBossAtlases[secretId];
      final secretCreature = run.secretRosterVisual(enemy, identity: secretId);
      // The live run can mutate between widget rebuilds. Never draw an
      // unrelated character in the interval before a critical image arrives.
      if (archon && secretAtlas == null && archonArt == null) continue;
      if (onCamera && enemy.hp > 0 &&
          (follower == null || !run.companionConcealed(follower))) {
        _paintTimedConditions(canvas, at, follower?.conditions ?? enemy.conditions);
      }
      final sparkWarning = follower == null ? run.turrisSparkWarning(enemy) : null;
      final thirdWarning = sparkWarning != null ||
          enemy.hp > 0 &&
          enemy.attacking &&
          target != null &&
          (enemy.thirdGroundImpacts().isNotEmpty ||
              enemy.thirdShotAngles.isNotEmpty);
      final irideficeEffects = secretId == 'secret_iridefice'
          ? dropImages[_irideficeEffects]?.image : null;
      if (secretId == 'secret_iridefice') {
        _paintSecretAnchors(canvas, at, run.secretIrideficeAnchors, irideficeEffects);
      }
      final openWarnings = follower == null
          ? run.enemyOpenWarnings(enemy).toList(growable: false)
          : const <LiteSecretCue>[];
      final secretCue =
          run.secretBossCue(enemy) ??
          run.secretRosterCue(enemy) ??
          run.patalpaShovelWarning(enemy);
      final annexCue = run.annexArenaWarning(enemy) ?? run.posteaGuardWarning(enemy);
      if (openWarnings.isNotEmpty) {
        for (final cue in openWarnings) {
          _paintSecretCue(canvas, cue, terrain: false);
        }
      } else if (annexCue case final warning?) {
        _paintSecretCue(canvas, warning, terrain: false);
      } else if (secretCue case final secret?) {
        _paintSecretCue(canvas, secret, terrain: false, irideficeEffects: irideficeEffects);
      } else if (run.stormWarning(enemy) case final storm?) {
        _paintStormWarning(canvas, storm);
      } else if (sparkWarning != null) {
        _paintTurrisSparkWarning(canvas, at, sparkWarning, enemy.windup);
      } else if (thirdWarning) {
        _thirdAttackWarning(canvas, enemy);
      } else if (enemy.fayrekGuarding || enemy.fordGuarding) {
        _oval(
          canvas,
          at,
          2.48,
          1.52,
          const Color(0x386b3928),
          stroke: const Color(0xffe5ba83),
          strokeWidth: .055,
        );
      } else if (enemy.kind == LiteEnemyKind.pustryth && enemy.attacking) {
        _paintPustrythWindup(canvas, run, enemy);
      } else if (archon && enemy.attacking) {
        _paintArchonWarning(canvas, run, enemy);
      } else if (follower == null && enemy.attacking && target != null) {
        _astralWarning(canvas, enemy);
      }

      if (enemy.kind == LiteEnemyKind.veyrth &&
          enemy.preparingBeam &&
          enemy.hp > 0) {
        _beamWarning(
          canvas,
          at,
          _offset(run.finalBeamPreviewEnd(enemy)),
          enemy.windup,
        );
      }
      final verdict = enemy.mirror?.chargingVerdict ?? false;
      if (enemy.hp > 0 && verdict && target != null) {
        _verdictMark(canvas, _offset(target), enemy.windup);
      }
      if (enemy.kind == LiteEnemyKind.megaPolloBionico) {
        _paintMegaPolloMechanics(canvas, run, enemy, visible, masked);
      } else if (enemy.kind == LiteEnemyKind.scienziatoPazzo) {
        if (onCamera && enemy.scientistHealRemaining > 0) {
          _paintScientistMending(canvas, at, enemy.scientistHealRemaining);
        } else if (enemy.scientistCue case final cue?
            when !masked(cue.mark) && (onCamera || visible.contains(_offset(cue.mark)))) {
          _paintScientistWarning(canvas, cue, enemy.windup);
        }
      } else if (follower == null && enemy.hp > 0 &&
          enemy.attacking &&
          !archon &&
          secretCue == null &&
          annexCue == null &&
          openWarnings.isEmpty &&
          !thirdWarning &&
          !enemy.preparingBeam &&
          !verdict &&
          !enemy.banditWarden &&
          (onCamera || (target != null && visible.contains(_offset(target))))) {
        if (!enemy.preparingSpheres) _enemyWarning(canvas, enemy);
      }
      if (!onCamera) continue;
      final size = enemy.banditWarden
          ? 4.4
          : _enemyScale(enemy.kind) *
                (enemy.kind == LiteEnemyKind.patalpa ? enemy.patalpaScale : 1);
      if (run.isFloorMimic(enemy)) {
        jobs.add((
          at.dy,
          () => _paintSuspendedMimic(
            canvas,
            at,
            enemy,
            chestArt,
            target == null ? player : _offset(target),
            time,
            phase,
          ),
        ));
        continue;
      }
      final posteaGuard = enemy.kind == LiteEnemyKind.guardiaMinorePostea ||
          enemy.kind == LiteEnemyKind.guardiaElitePostea;
      if (enemy.hp > 0 && target != null && !posteaGuard) {
        _paintEnemyReleaseInk(canvas, enemy, at, _offset(target), size);
      }
      if (enemy.kind == LiteEnemyKind.scienziatoPazzo) {
        // Keep the landing point legible on dark metal during the leap.
        _oval(canvas, at, size * 1.18, size * .46, const Color(0xe3020103));
      } else {
        _shadow(
          canvas,
          at,
          secretAtlas == null ? size * .59 : secretAtlas.width * .38,
          secretAtlas == null ? size * .23 : secretAtlas.width * .13,
        );
      }
      final posteaFacing = enemy.posteaBossFacing;
      final bossFacing = enemy.poseFacing;
      final megaPolloArt = enemy.kind == LiteEnemyKind.megaPolloBionico
          ? _megaPolloArtForPhase(enemy.megaPolloPhase)
          : null;
      final scientistArt = enemy.kind == LiteEnemyKind.scienziatoPazzo
          ? _eightCelInkAtlas(
              dropImages[OculumLiteArena.scientistDirectionalArt]?.image,
            )
          : null;
      final hasPosteaDirectionalArt =
          megaPolloArt != null || scientistArt != null;
      final baghestInk = _baghestDirectionalInk(enemy);
      if (posteaFacing != null && enemy.hp > 0 && !hasPosteaDirectionalArt) {
        jobs.add((at.dy + .002, () {
          _paintPosteaPrototypeFacing(canvas, at, size, posteaFacing);
        }));
      }
      jobs.add((
        at.dy,
        () {
          final time = displayedTime;
          if (clockStopped) _paintPocketWatchStasis(canvas, at, size, run.pocketWatchRemaining);
          final guard = enemy.guard;
          final bodyFacing = posteaGuard && target == null
              ? enemy.bodyFacingRight
              :
              (follower != null || secretAtlas != null || enemy.kind == LiteEnemyKind.bunnys ||
                      enemy.kind.canonicalId != null) &&
                  ((!enemy.attacking && enemy.strikePose <= 0) ||
                      (enemy.kind == LiteEnemyKind.rondineGuglie &&
                          target != null &&
                          (target.x - at.dx).abs() < .04))
              ? enemy.bodyFacingRight
              : null;
          final facingTarget = flight != null
              ? at.dx + flight.position.x - flight.end!.x
              : bodyFacing != null
              ? at.dx + (bodyFacing ? 1 : -1)
              : guard != null && target == null
              ? at.dx + guard.facing.x
              : target == null
              ? player.dx
              : target.x;
          if (guard != null &&
              enemy.hp > 0 &&
              guard.mode != LiteGuardMode.ronda) {
            final tint = guard.mode == LiteGuardMode.allerta
                ? const Color(0xfff38867)
                : const Color(0xffefc184);
            final signal =
                at - Offset(0, _enemyHeight(enemy.kind) * size + .44);
            _lines(canvas, [signal - const Offset(0, .19), signal], tint, .05);
            _oval(canvas, signal + const Offset(0, .09), .055, .055, tint);
          }
          final lift = flight == null
              ? enemy.scientistLeapHeight
              : math.sin(phase * math.pi) * (flight.silent ? .18 : size * .94);
          final forestGaitAtlas = enemy.kind == LiteEnemyKind.forestDemon &&
                  flight == null && !clockStopped
              ? dropImages[_adultForestGaitArt]?.image
              : null;
          final forestGaitFrame = forestGaitAtlas == null
              ? null
              : _adultForestGaitFrame(enemy, animationLead);
          final fayrekAtRest = enemy.kind == LiteEnemyKind.fayrek &&
              flight == null && enemy.hp > 0 && !enemy.attacking &&
              enemy.strikePose <= 0 && enemy.clashRemaining <= 0 &&
              !enemy.tacticallyDashing && enemy.stride.speed < .08;
          final canPaintFayrekPose =
              enemy.kind == LiteEnemyKind.fayrek &&
              follower == null &&
              flight == null &&
              enemy.hp > 0;
          final fayrekPoseArt = !canPaintFayrekPose
              ? null
              : enemy.fayrekGuarding
              ? _fayrekGuardInkArt
              : fayrekAtRest
              ? _fayrekIdleInkArt
              : _fayrekReleaseInkArt[enemy.fayrekReleasedAttack];
          if (fayrekPoseArt != null && !dropImages.containsKey(fayrekPoseArt)) {
            requestCanonicalMotion?.call(fayrekPoseArt);
          }
          final fayrekPose = _eightCelInkAtlas(dropImages[fayrekPoseArt]?.image);
          final fayrekWalk = flight == null && !clockStopped && follower == null
              ? _fayrekWalkFrame(enemy, animationLead)
              : null;
          if (fayrekWalk != null && !dropImages.containsKey(fayrekWalk.art)) {
            requestCanonicalMotion?.call(fayrekWalk.art);
          }
          final fayrekWalkAtlas = fayrekWalk == null
              ? null
              : _fayrekWalkImage(dropImages[fayrekWalk.art]?.image);
          if (canPaintFayrekPose &&
              enemy.attacking &&
              !enemy.fayrekGuarding &&
              !enemy.fayrekSweeping) {
            final attack = enemy.fayrekBite
                ? LiteFayrekAttack.bite
                : LiteFayrekAttack.trunk;
            final art = _fayrekReleaseInkArt[attack]!;
            if (!dropImages.containsKey(art)) {
              requestCanonicalMotion?.call(art);
            }
          }
          final facesRight = forestGaitFrame != null ||
              hasPosteaDirectionalArt || baghestInk != null ||
              fayrekPose != null || fayrekWalkAtlas != null ||
              (enemy.bossFacing == null
                  ? facingTarget >= at.dx
                  : bossFacing.direction.x >= 0);
          final defense = follower == null
              ? enemy.guardVisual
              : run.companionConcealed(follower) ? null : follower.guardVisual;
          _actor(
            canvas,
            at - Offset(0, lift),
            size * (facesRight ? 1 : -1),
            size * _guardCompression(defense),
            () {
              if (flight != null && phase < 1)
                canvas.rotate(-.20 * math.sin(phase * math.pi));
              if (enemy.kind == LiteEnemyKind.megaPolloBionico) {
                if (megaPolloArt == null) {
                  _paintMegaPolloPrototype(canvas, enemy, time);
                } else {
                  _paintMegaPolloInk(canvas, megaPolloArt, enemy);
                }
                return;
              }
              if (baghestInk != null) {
                _paintEightCelInk(
                  canvas,
                  baghestInk,
                  bossFacing.index,
                  3.40,
                );
                return;
              }
              if (enemy.kind == LiteEnemyKind.scienziatoPazzo) {
                if (scientistArt == null) {
                  _paintScientistPrototype(canvas, enemy, time);
                } else {
                  _paintScientistInk(canvas, scientistArt, enemy);
                }
                return;
              }
              if (posteaGuard) {
                final kicking = run.posteaGuardKicking(enemy);
                final atlas = _eightCelInkAtlas(
                  dropImages[OculumLiteArena.posteaGuardsInk]?.image,
                );
                if (atlas == null) {
                  _paintPosteaGuardPrototype(canvas, enemy, time, kicking: kicking);
                } else {
                  _paintPosteaGuardInk(canvas, atlas, enemy, kicking: kicking);
                }
                return;
              }
              if (secretAtlas != null) {
                _paintSecretBoss(canvas, secretAtlas, dropImages[secretAtlas.asset]?.image,
                    enemy, size, animationLead);
                return;
              }
              if (secretCreature != null) {
                _paintSecretArtPending(canvas, secretCreature.width / size);
                return;
              }
              if (enemy.errato case final wrong?) {
                if (_heroSprites.erratoMotion case final atlas?) {
                  _paintErratoMotion(
                    canvas,
                    atlas,
                    wrong,
                    enemy.stride,
                    time,
                    casting: enemy.attacking || enemy.strikePose > 0,
                    fallen: enemy.hp <= 0,
                    ward: enemy.erratoWard,
                  );
                  return;
                }
              }
              if (_heroSprites.costruttoGait case final atlas?
                  when enemy.kind == LiteEnemyKind.costrutto) {
                _paintCostruttoMinore(
                  canvas,
                  atlas,
                  enemy.stride,
                  animationLead,
                  fallen: enemy.hp <= 0,
                  fallProgress: flight == null ? 1 : phase,
                  winding: enemy.attacking,
                  release: enemy.strikePose,
                  dashing: _enemyIsDashing(enemy),
                  hurt: enemy.hitFlash,
                );
                return;
              }
              if (enemy.kind == LiteEnemyKind.miruscyrus &&
                  _heroSprites.bestiary[enemy.kind] != null) {
                _paintMiruscyrus(
                  canvas,
                  _heroSprites.bestiary[enemy.kind]!,
                  enemy.stride,
                  animationLead,
                  fallen: enemy.hp <= 0,
                  fallProgress: flight == null ? 1 : phase,
                  dashing: _enemyIsDashing(enemy),
                  winding: enemy.attacking,
                  release: enemy.strikePose,
                  hurt: enemy.hitFlash,
                );
                return;
              }
              if (_heroSprites.bestiary[enemy.kind] case final atlas?
                  when enemy.kind == LiteEnemyKind.solrel) {
                _paintSolrel(
                  canvas,
                  atlas,
                  enemy.stride,
                  time,
                  animationLead,
                  fallen: enemy.hp <= 0,
                  dashing: _enemyIsDashing(enemy),
                  winding: enemy.attacking,
                  release: enemy.strikePose,
                  hurt: enemy.hitFlash,
                );
                return;
              }
              if (enemy.kind == LiteEnemyKind.pustryth) {
                if (_heroSprites.bestiary[enemy.kind] case final atlas?) {
                  _paintPustryth(
                    canvas,
                    atlas,
                    enemy.stride,
                    animationLead,
                    fallen: enemy.hp <= 0,
                    fallProgress: flight == null ? 1 : phase,
                    dashing: _enemyIsDashing(enemy),
                    windup: enemy.windup,
                    release: enemy.strikePose,
                    hurt: enemy.hitFlash,
                  );
                }
                return;
              }
              if (enemy.kind.canonicalLiveries.isNotEmpty) {
                final motionArt = _canonicalMotionArt(
                  enemy.kind, enemy.livery, run.seed,
                );
                if (motionArt != null && !dropImages.containsKey(motionArt)) {
                  requestCanonicalMotion?.call(motionArt);
                }
                final motion = _canonicalPoseAtlas(dropImages[motionArt]?.image);
                final atlas = _heroSprites.bestiary[enemy.kind];
                if (atlas != null || motion != null) {
                  _paintCanonicalCreature(
                    canvas,
                    atlas,
                    enemy.kind,
                    enemy.stride,
                    time + enemy.id * .31,
                    animationLead,
                    livery: enemy.livery,
                    motion: motion,
                    variants:
                        dropImages[OculumLiteArena.canonicalVariantBodies[enemy
                                .kind]]
                            ?.image,
                    fallen: enemy.hp <= 0,
                    windup: enemy.windup,
                    release: enemy.strikePose,
                    fleeing: enemy.shockSource != null,
                    golemLifeLossRatio: enemy.golemLifeLossRatio,
                  );
                }
                return;
              }
              if (fayrekWalk != null && fayrekWalkAtlas != null) {
                _paintFayrekWalk(canvas, fayrekWalkAtlas, fayrekWalk.cel);
                return;
              }
              if (fayrekPose != null) {
                _paintEightCelInk(
                  canvas, fayrekPose, bossFacing.index, 3.22,
                  groundPivot: 238,
                );
                return;
              }
              if (enemy.kind != LiteEnemyKind.miruscyrus &&
                  OculumLiteArena.bestiaryBodies.containsKey(enemy.kind)) {
                if (_heroSprites.bestiary[enemy.kind] case final atlas?) {
                  _paintBestiaryBody(
                    canvas,
                    atlas,
                    enemy.kind,
                    enemy.stride,
                    time,
                    animationLead,
                    fallen: enemy.hp <= 0,
                    dashing:
                        _enemyIsDashing(enemy) ||
                        enemy.fordCharging ||
                        enemy.kind == LiteEnemyKind.fayrek && enemy.attacking ||
                        enemy.kind.armoredArmadillo &&
                            enemy.attacking &&
                            enemy.windup < .19,
                    striking: enemy.strikePose > 0,
                    quiet:
                        neutralCreatures.contains(enemy) &&
                        enemy.attackTarget == null,
                  );
                }
                return;
              }
              if (enemy.kind == LiteEnemyKind.bunnys) {
                _paintBunnys(
                  canvas,
                  dropImages[OculumLiteArena.bunnysArt]?.image,
                  dropImages[OculumLiteArena.bunnysGait]?.image,
                  enemy.stride,
                  animationLead,
                  time,
                  fallen: enemy.hp <= 0,
                  casting: enemy.windup > 0 || enemy.strikePose > 0,
                );
                return;
              }
              if (_RosterMotion.forEnemy(enemy.kind) case final motion?) {
                if (_paintRosterMotion(
                      canvas,
                      _heroSprites.rosterMotion,
                      motion,
                      height: _enemyHeight(enemy.kind),
                      stride: enemy.stride,
                      lead: animationLead,
                      sprintSpeed: enemy.kind.speed * .86,
                      down: enemy.hp <= 0,
                      dashing: _enemyIsDashing(enemy),
                      charging: enemy.attacking,
                      striking: enemy.strikePose > 0,
                      hurt: enemy.hitFlash,
                    ) !=
                    null) {
                  return;
                }
              }
              if (_RosterFinisher.forEnemy(enemy.kind) case final finish?) {
                if (_paintRosterFinish(
                  canvas,
                  _heroSprites.rosterFinish,
                  finish,
                  height: finish.height(hero: false),
                  fallen: enemy.hp <= 0,
                  fallAge: flight == null || run.finished
                      ? null
                      : time - flight.time,
                  charge: finish.enemyCharge(run, enemy),
                )) {
                  return;
                }
              }
              if (baghestArt case final art?
                  when enemy.kind == LiteEnemyKind.baghest &&
                      dropImages[OculumLiteArena.baghestMotion]?.image ==
                          null) {
                final h = _enemyHeight(enemy.kind);
                if (enemy.hp <= 0) {
                  canvas.rotate(1.24);
                } else if (enemy.windup > 0) {
                  canvas.rotate(-.09);
                }
                final wide = h * art.width / art.height;
                canvas.drawImageRect(
                  art,
                  Rect.fromLTWH(
                    0,
                    0,
                    art.width.toDouble(),
                    art.height.toDouble(),
                  ),
                  Rect.fromLTWH(-wide * .5, -h, wide, h),
                  _monsterSampler,
                );
                return;
              }
              if (archon) {
                final gait = dropImages[OculumLiteArena.archonGait]?.image;
                if (gait == null) {
                  _paintArchon(canvas, archonArt!, enemy, time);
                } else {
                  _paintAuthoredGait(
                    canvas,
                    gait,
                    enemy.stride,
                    animationLead,
                    fallen: enemy.hp <= 0,
                    dashing: _enemyIsDashing(enemy),
                    windup: enemy.attacking || enemy.chamberWarning != null,
                    striking: enemy.strikePose > 0,
                    height: 3.3,
                  );
                }
                return;
              }
              if (enemy.kind == LiteEnemyKind.baghest &&
                  dropImages[OculumLiteArena.baghestMotion]?.image != null) {
                _paintBaghestGait(
                  canvas,
                  dropImages[OculumLiteArena.baghestMotion]!.image,
                  enemy,
                  animationLead,
                );
                return;
              }
              if (dropImages[OculumLiteArena.cryptGaits]?.image
                  case final atlas?
                  when enemy.kind == LiteEnemyKind.funerys ||
                      enemy.kind == LiteEnemyKind.gelycryn) {
                _paintCreatureGait(
                  canvas,
                  atlas,
                  enemy.kind == LiteEnemyKind.funerys ? 0 : 4,
                  enemy.stride,
                  animationLead,
                  height: 2.65,
                  fallen: enemy.hp <= 0,
                  sunkenCrab: enemy.kind == LiteEnemyKind.gelycryn,
                  winding: enemy.attacking,
                  striking: enemy.strikePose > 0,
                  dashing: _enemyIsDashing(enemy),
                );
                return;
              }
              final phaseBoss =
                  enemy.kind == LiteEnemyKind.veyrth ||
                  enemy.kind == LiteEnemyKind.minionVeyrth;
              final mirror = enemy.mirror;
              final encounterSprite = switch (enemy.kind) {
                LiteEnemyKind.funerys => 0,
                LiteEnemyKind.vegliante => 1,
                LiteEnemyKind.sacrycrab => 2,
                LiteEnemyKind.gelycryn => 3,
                LiteEnemyKind.lapysrieth => 4,
                _ => null,
              };
              if (encounterSprite != null && thirdEncounters != null) {
                _paintThirdActor(
                  canvas,
                  thirdEncounters!,
                  encounterSprite,
                  _enemyHeight(enemy.kind),
                  time,
                  enemy.stride.strength,
                  charging: enemy.attacking,
                  strike: enemy.strikePose,
                  fallen: enemy.hp <= 0,
                  encounterAtlas: true,
                );
                return;
              }
              if (dropImages[OculumLiteArena.aerovyrGait]?.image
                  case final atlas? when enemy.kind == LiteEnemyKind.aerovyr) {
                _paintAuthoredGait(
                  canvas,
                  atlas,
                  enemy.stride,
                  animationLead,
                  fallen: enemy.hp <= 0,
                  dashing: _enemyIsDashing(enemy),
                  windup: enemy.attacking,
                  striking: enemy.strikePose > 0,
                  height: 3.15,
                );
                return;
              }
              final sprite = _thirdEnemySprite(enemy.kind);
              if (sprite != null && thirdArt != null) {
                _paintThirdActor(
                  canvas,
                  thirdArt!,
                  sprite,
                  _enemyHeight(enemy.kind),
                  time,
                  enemy.stride.strength,
                  charging: enemy.attacking,
                  strike: enemy.strikePose,
                  fallen: enemy.hp <= 0,
                  shade: switch (enemy.kind) {
                    LiteEnemyKind.funerys => const Color(0xffa491c0),
                    LiteEnemyKind.vegliante => const Color(0xffe6bc9a),
                    LiteEnemyKind.gelycryn => const Color(0xffa6e6f1),
                    LiteEnemyKind.lapysrieth => const Color(0xffc8def0),
                    _ => null,
                  },
                );
                return;
              }
              if (_heroSprites.bestiary[enemy.kind] case final atlas?
                  when _forestPosteaMotionArt.containsKey(enemy.kind)) {
                _paintForestPosteaMotion(
                  canvas,
                  atlas,
                  enemy.kind,
                  enemy.stride,
                  time,
                  animationLead,
                  fallen: enemy.hp <= 0,
                  dashing: _enemyIsDashing(enemy),
                  winding: enemy.attacking,
                  striking: enemy.strikePose > 0,
                  hurt: enemy.hitFlash > 0,
                );
                return;
              }
              if (forestGaitFrame != null) {
                _paintAdultForestGait(canvas, forestGaitAtlas!, forestGaitFrame);
                return;
              }
              if (dropImages[OculumLiteArena.forestGait]?.image
                  case final atlas?
                  when enemy.kind == LiteEnemyKind.babyForestDemon ||
                      enemy.kind == LiteEnemyKind.forestDemon) {
                _paintCreatureGait(
                  canvas,
                  atlas,
                  enemy.kind == LiteEnemyKind.babyForestDemon ? 0 : 4,
                  enemy.stride,
                  animationLead,
                  fallen: enemy.hp <= 0,
                  winding: enemy.attacking,
                  striking: enemy.strikePose > 0,
                  dashing: _enemyIsDashing(enemy),
                );
                return;
              }
              if (dropImages[OculumLiteArena.lesserDemons]?.image
                  case final atlas?
                  when enemy.kind == LiteEnemyKind.demoneMinore ||
                      enemy.kind == LiteEnemyKind.demoneIntermedio) {
                _paintCreatureGait(
                  canvas,
                  atlas,
                  enemy.kind == LiteEnemyKind.demoneMinore ? 0 : 4,
                  enemy.stride,
                  animationLead,
                  fallen: enemy.hp <= 0,
                  winding: enemy.attacking,
                  striking: enemy.strikePose > 0,
                  dashing: _enemyIsDashing(enemy),
                );
                return;
              }
              if (dropImages[OculumLiteArena.posteaGaits]?.image
                  case final atlas?
                  when enemy.kind == LiteEnemyKind.dronePostea ||
                      enemy.kind == LiteEnemyKind.ragnoSaldatore) {
                _paintCreatureGait(
                  canvas,
                  atlas,
                  enemy.kind == LiteEnemyKind.ragnoSaldatore ? 0 : 4,
                  enemy.stride,
                  animationLead,
                  height: 2.68,
                  fallen: enemy.hp <= 0,
                  winding: enemy.attacking,
                  striking: enemy.strikePose > 0,
                  dashing: _enemyIsDashing(enemy),
                );
                return;
              }
              final infernalGait = switch (enemy.kind) {
                LiteEnemyKind.costrutto =>
                  dropImages[OculumLiteArena.golemGait]?.image,
                LiteEnemyKind.corrottoRosso =>
                  dropImages[OculumLiteArena.redGait]?.image,
                LiteEnemyKind.diavolo =>
                  dropImages[OculumLiteArena.devilGait]?.image,
                LiteEnemyKind.demoneMaggiore =>
                  dropImages[OculumLiteArena.demonGait]?.image,
                _ => null,
              };
              if (infernalGait != null) {
                if (enemy.fiveFlames && enemy.hp > 0) {
                  _paintInfernalCrown(
                    canvas,
                    Offset.zero,
                    time,
                    enemy.attacking ? 1 : .7,
                  );
                }
                _paintAuthoredGait(
                  canvas,
                  infernalGait,
                  enemy.stride,
                  animationLead,
                  fallen: enemy.hp <= 0,
                  dashing: _enemyIsDashing(enemy),
                  windup: enemy.attacking,
                  striking: enemy.strikePose > 0,
                  height: 2.95,
                );
                return;
              }
              if (dropImages[OculumLiteArena.divoramituGait]?.image
                  case final atlas?
                  when enemy.burrow != null ||
                      enemy.kind == LiteEnemyKind.cuccioloDivoramitu) {
                _paintDivoramitu(
                  canvas,
                  atlas,
                  enemy.stride,
                  animationLead,
                  leap: enemy.burrow?.progress,
                  fallen: enemy.hp <= 0,
                  juvenile: enemy.kind == LiteEnemyKind.cuccioloDivoramitu,
                );
                return;
              }
              if (LiteAnimal.forCreature(enemy.kind) case final animal?
                  when faunaArt != null) {
                _animalSprite(
                  canvas,
                  faunaArt!,
                  animal,
                  enemy.stride,
                  animationLead,
                  enemy.attacking,
                  enemy.hitFlash > 0,
                  fallen: enemy.hp <= 0,
                );
                return;
              }
              final infernal = _infernalRow(enemy.kind);
              if (infernal != null && infernalArt != null) {
                if (enemy.fiveFlames)
                  _paintInfernalCrown(
                    canvas,
                    Offset.zero,
                    time,
                    enemy.windup > 0 ? 1 : .7,
                  );
                if (enemy.burrow case final track?) {
                  canvas.translate(
                    0,
                    -math.sin(track.progress * math.pi) * 1.42,
                  );
                }
                _solarActor(
                  canvas,
                  infernalArt!,
                  infernal,
                  animationLead,
                  enemy.stride,
                  enemy.windup,
                  enemy.strikePose,
                  enemy.hitFlash,
                  columns: 6,
                  fallen: enemy.hp <= 0,
                );
                return;
              }
              if (dropImages[OculumLiteArena.solarGaits]?.image
                  case final atlas?
                  when enemy.kind == LiteEnemyKind.guardiaSolare ||
                      enemy.kind == LiteEnemyKind.eliteSolare) {
                if (enemy.hp > 0 &&
                    !enemy.attacking &&
                    enemy.strikePose <= 0 &&
                    !_enemyIsDashing(enemy) &&
                    _paintSolarMarch(
                      canvas,
                      _heroSprites.rosterFinish,
                      elite: enemy.kind == LiteEnemyKind.eliteSolare,
                      stride: enemy.stride,
                      lead: animationLead,
                      sprintSpeed: enemy.kind.speed * .94,
                    )) {
                  return;
                }
                _paintCreatureGait(
                  canvas,
                  atlas,
                  enemy.kind == LiteEnemyKind.guardiaSolare ? 0 : 4,
                  enemy.stride,
                  animationLead,
                  fallen: enemy.hp <= 0,
                  winding: enemy.attacking,
                  striking: enemy.strikePose > 0,
                  dashing: _enemyIsDashing(enemy),
                  dashFrame: true,
                );
                return;
              }
              if (_heroSprites.bestiary[enemy.kind] case final atlas?
                  when _solarColossusArt.containsKey(enemy.kind)) {
                final striking = enemy.strikePose > 0;
                final cycle = striking
                    ? math.max(0, enemy.combatCycle - 1)
                    : enemy.combatCycle;
                _paintSolarColossus(
                  canvas,
                  atlas,
                  enemy.kind,
                  enemy.stride,
                  animationLead,
                  fallen: enemy.hp <= 0,
                  dashing: _enemyIsDashing(enemy),
                  winding: enemy.attacking,
                  striking: striking,
                  hurt: enemy.hitFlash > 0,
                  mace:
                      enemy.kind == LiteEnemyKind.guardianoSolare &&
                      (striking || enemy.attacking) &&
                      cycle % 3 == 2,
                  maceAtlas: _heroSprites.solarMace,
                );
                return;
              }
              final solarRow = _solarRow(enemy.kind);
              if (solarRow != null && solarArt != null) {
                _solarActor(
                  canvas,
                  solarArt!,
                  solarRow,
                  animationLead,
                  enemy.stride,
                  enemy.windup,
                  enemy.strikePose,
                  enemy.hitFlash,
                  fallen: enemy.hp <= 0,
                );
                return;
              }
              if (phaseBoss) {
                final gait = dropImages[OculumLiteArena.veyrthMotion]?.image;
                if (gait != null && enemy.kind == LiteEnemyKind.veyrth) {
                  if (!bossIsTangible && enemy.hp > 0) {
                    canvas.saveLayer(
                      null,
                      Paint()..color = const Color(0x809e81d3),
                    );
                  }
                  _paintAuthoredGait(
                    canvas,
                    gait,
                    enemy.stride,
                    animationLead,
                    fallen: enemy.hp <= 0,
                    dashing: _enemyIsDashing(enemy),
                    windup: enemy.attacking,
                    striking: enemy.strikePose > 0,
                    height: 3.25,
                  );
                  if (!bossIsTangible && enemy.hp > 0) canvas.restore();
                  return;
                }
                _paintVeyrth(
                  canvas,
                  bossArt,
                  enemy,
                  bossIsTangible,
                  time,
                  animationLead,
                );
                return;
              }
              final nightRow = _nightEnemyRow(enemy.kind);
              if (nightActors != null && nightRow != null) {
                _newActor(
                  canvas,
                  nightActors!,
                  nightRow,
                  _newFrame(
                    enemy.stride,
                    animationLead,
                    preparing: enemy.attacking,
                    hitting: enemy.strikePose > 0,
                  ),
                  height: _enemyHeight(enemy.kind),
                  stride: enemy.stride,
                  animationLead: animationLead,
                  species: enemy.kind,
                  windup: enemy.attacking ? enemy.windup : null,
                  strike: math.max(0, enemy.strikePose - animationLead),
                  hurt: enemy.hitFlash,
                  fallen: enemy.hp <= 0,
                );
                return;
              }
              final creature = _newCreatureRow(enemy.kind);
              if (newActors != null && creature != null) {
                _newActor(
                  canvas,
                  newActors!,
                  creature,
                  _newFrame(
                    enemy.stride,
                    animationLead,
                    preparing: enemy.attacking,
                    hitting:
                        enemy.strikePose > 0 ||
                        (enemy.kind != LiteEnemyKind.rasvyr &&
                            enemy.kind != LiteEnemyKind.orbryx &&
                            enemy.hitFlash > 0),
                  ),
                  height: _enemyHeight(enemy.kind),
                  stride: enemy.stride,
                  animationLead: animationLead,
                  species: enemy.kind,
                  windup: enemy.attacking ? enemy.windup : null,
                  dashing: _enemyIsDashing(enemy),
                  strike: math.max(0, enemy.strikePose - animationLead),
                  hurt: enemy.hitFlash,
                  fallen: enemy.hp <= 0,
                  sunkenDefeat: enemy.kind == LiteEnemyKind.rasvyr,
                );
                return;
              }
              if (mirror != null) {
                if (casts[enemy.id] case final cast? when enemy.hp > 0) {
                  _applyArtGesture(canvas, cast);
                }
                final tone = switch (enemy.kind) {
                  LiteEnemyKind.luce => const OculumLiteAppearance(
                    cloth: Color(0xff96876e),
                    accent: Color(0xffefcb7a),
                    hair: Color(0xff875b4f),
                  ),
                  LiteEnemyKind.ombra => const OculumLiteAppearance(
                    cloth: Color(0xff47304d),
                    accent: Color(0xffbc7fb1),
                    hair: Color(0xff28202a),
                  ),
                  _ => const OculumLiteAppearance(
                    cloth: Color(0xff514060),
                    accent: Color(0xffac8e7a),
                    hair: Color(0xff393240),
                  ),
                };
                final copied = run.coopFighters
                    .where((fighter) => fighter.id == mirror.playerId)
                    .firstOrNull;
                final sourceLook = copied == null
                    ? appearance
                    : guestAppearances[copied.account] ??
                          oculumLiteDefaultAppearance(mirror.hero);
                final mirrorAppearance = run.coopImpostorUndercover(enemy)
                    ? sourceLook
                    : sourceLook.copyWith(
                  cloth: tone.cloth,
                  accent: tone.accent,
                  hair: mirror.hero == LiteHero.duplicatore
                      ? sourceLook.hair
                      : tone.hair,
                );
                _hero(
                  canvas,
                  mirrorAppearance,
                  mirror.weapon,
                  time,
                  hero: mirror.hero,
                  sprites: _heroSprites,
                  figureArt:
                      mirror.hero == LiteHero.evasore &&
                          _hasDefaultAppearance(appearance, mirror.hero)
                      ? _heroSprites.evasore
                      : null,
                  poseArt: _poses(mirrorAppearance),
                  heads: _heads(mirrorAppearance),
                  gearArt: weapons[mirror.weapon],
                  fallen: enemy.hp <= 0,
                  phantom:
                      mirror.intangible > 0 || mirror.shadowVeilRemaining > 0,
                  preparingAttack: enemy.attacking,
                  stride: enemy.stride,
                  animationLead: animationLead,
                  moving: enemy.stride.strength > .05,
                  aiming: Offset(
                    (facingTarget - at.dx).abs(),
                    (target?.y ?? player.dy) - at.dy,
                  ),
                  attackElapsed: enemy.attacking
                      ? .11
                      : enemy.strikePose > 0
                      ? .24 - enemy.strikePose
                      : null,
                );
                return;
              }
              final atlas = _usesPosteaAtlas(enemy.kind)
                  ? posteaMonsters
                  : monsters;
              if (dropImages[_patalpaAtlasArt]?.image case final art?
                  when enemy.kind == LiteEnemyKind.patalpa) {
                _paintPatalpaAtlas(canvas, art, enemy, animationLead);
                return;
              }
              if (enemy.kind == LiteEnemyKind.patalpa ||
                  atlas == null ||
                  !_paintMonster(
                    canvas,
                    atlas,
                    enemy.kind,
                    enemy.id,
                    enemy.stride,
                    time,
                    animationLead,
                    fallen: enemy.hp <= 0,
                    windup: enemy.attacking ? enemy.windup : null,
                    hitFlash: enemy.hitFlash,
                    banditGaits: banditGaits,
                    strike: enemy.strikePose,
                    clashing: enemy.clashRemaining > 0,
                  )) {
                _enemy(
                  canvas,
                  enemy.kind,
                  fallen: enemy.hp <= 0,
                  time: time + at.dx * .22,
                  cannonRaised: enemy.cannonRaised,
                  shovelTilt: enemy.attacking
                      ? -.82
                      : enemy.strikePose > 0
                      ? .73
                      : 0,
                );
              }
            },
            pigment: follower != null && run.companionConcealed(follower)
              ? (Paint()..color = const Color(0x72ffffff))
              : switch (enemy.livery) {
              LiteEnemyLivery.braci => _emberLivery,
              LiteEnemyLivery.eclissi => _eclipseLivery,
              _ => null,
            },
          );
          if (defense != null) {
            _paintBlockGuard(canvas, at - Offset(0, lift), defense, scale: size);
          }
          if (enemy.kind == LiteEnemyKind.aerovyr && enemy.hp > 0) {
            _paintStormBody(
              canvas,
              at - Offset(0, lift),
              size,
              run.aerovyrPhase(enemy),
              time,
            );
          }
          if (enemy.hp > 0) {
            final leapHeight = enemy.burrow == null
                ? 0.0
                : math.sin(enemy.burrow!.progress * math.pi) * 1.42 * size;
            final barHeight =
                (secretAtlas?.height ?? _enemyHeight(enemy.kind) * size) +
                .13 + leapHeight + enemy.scientistLeapHeight;
            final barAt = at - Offset(0, barHeight);
            if (follower == null && enemy.lapyguardShield > 0) {
              _oval(
                canvas,
                at - Offset(0, .54 * size),
                enemy.radius * 2.45 * size,
                1.07 * size,
                Colors.transparent,
                stroke: const Color(0xffa4cfe4).withValues(
                  alpha: .32 +
                      .55 * (enemy.lapyguardShield / enemy.lapyguardCapacity),
                ),
                strokeWidth: .064 * size,
              );
            }
            if (enemy.sunkenCrabMove case final move? when follower == null) {
              final label = TextPainter(
                text: TextSpan(
                  text: move.label,
                  style: TextStyle(
                    color: move.element == LiteDamageElement.ghiaccio
                        ? const Color(0xffb0e8fa)
                        : const Color(0xfff0d7ab),
                    fontSize: .34,
                    fontWeight: FontWeight.w700,
                    shadows: const [Shadow(color: Colors.black, blurRadius: .1)],
                  ),
                ),
                textDirection: TextDirection.ltr,
              )..layout();
              label.paint(canvas, barAt - Offset(label.width / 2, .37));
              label.dispose();
            }
            if (enemy.kind == LiteEnemyKind.veyrth && !bossIsTangible) {
              _oval(
                canvas,
                barAt,
                .92 * size,
                .12,
                const Color(0xff473251),
                stroke: _violet,
                strokeWidth: .036,
              );
            } else {
              final controller = run.ghostControllerOf(enemy);
              _health(
                canvas,
                barAt,
                enemy.hp / enemy.maxHp,
                size,
                controller != null
                    ? _LifeBarRole.playerSeats[run.coopPlayerSeat(
                        run.coopFighters.where(
                          (fighter) => fighter.id == controller,
                        ).firstOrNull,
                      )]
                    : follower != null && !follower.corrupted
                    ? _LifeBarRole.ally
                    : neutralCreatures.contains(enemy)
                    ? _LifeBarRole.gold
                    : run.coopImpostorFools(enemy, followedFighterId ?? 0)
                    ? _LifeBarRole.playerSeats[run.coopPlayerSeat(
                        run.coopFighters.where(
                          (fighter) => fighter.id == enemy.mirror?.playerId,
                        ).firstOrNull,
                      )]
                    : _LifeBarRole.enemy,
              );
            }
            if (enemy.bossShield > 0) {
              final shield = Rect.fromCenter(
                center: barAt - const Offset(0, .155),
                width: .86 * size,
                height: .056,
              );
              final paint = Paint()..color = _ink;
              canvas.drawRect(shield.inflate(.028), paint);
              canvas.drawRect(shield, paint..color = const Color(0xff30445a));
              canvas.drawRect(
                Rect.fromLTWH(
                  shield.left,
                  shield.top,
                  shield.width * enemy.bossShield / enemy.bossShieldCapacity,
                  shield.height,
                ),
                paint..color = const Color(0xffb8d9ef),
              );
            }
            if (enemy.boarCoreMaximumLife case final coreMax?) {
              final core = at + _offset(enemy.boarBelly - enemy.position);
              final glint = math.sin(time * 8) * .023;
              final edge = Path()
                ..moveTo(core.dx - .21, core.dy + .02)
                ..lineTo(core.dx - .09, core.dy - .09)
                ..lineTo(core.dx + .02, core.dy - .13 - glint)
                ..lineTo(core.dx + .19, core.dy - .02)
                ..lineTo(core.dx + .08, core.dy + .10)
                ..lineTo(core.dx - .04, core.dy + .13)
                ..close();
              canvas.drawPath(edge, Paint()..color = const Color(0xff35202a));
              canvas.drawPath(
                edge,
                Paint()
                  ..color = const Color(0xffd79165)
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = .032,
              );
              _health(
                canvas,
                barAt - const Offset(0, .13),
                enemy.boarCoreLife! / coreMax,
                size * .72,
                _LifeBarRole.gold,
              );
            }
            final frost = enemy.frozenTearStacks(time);
            if (frost > 0) {
              final inner = barAt + Offset(.48 * size, -.19);
              final tip = inner + Offset(.11, -.15 - .005 * frost);
              final shard = Path()
                ..moveTo(inner.dx, inner.dy - .04)
                ..lineTo(tip.dx, tip.dy)
                ..lineTo(inner.dx + .13, inner.dy + .02)
                ..close();
              canvas.drawPath(shard, Paint()..color = const Color(0xffa4d5e0));
              canvas.drawPath(
                shard,
                Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = .028
                  ..color = const Color(0xff171f32),
              );
            }
          }
          if (enemy.hitFlash > 0) {
            _hit(canvas, at - Offset(0, size * .58), size);
          }
        },
      ));
    }
    for (final clone in run.clones) {
      if (clone.capturedMonster != null) continue;
      final at = _offset(clone.position);
      if (!visible.contains(at) || masked(clone.position)) continue;
      final sneaking = run.companionConcealed(clone);
      if (clone.assassinDecoy) {
        final aimed = _offset(clone.poseAim);
        final side = aimed.dx < 0 ? -1.0 : 1.0;
        jobs.add((
          at.dy,
          () => _actor(
            canvas,
            at,
            side,
            1,
            () => _hero(
              canvas,
              oculumLiteDefaultAppearance(LiteHero.assassino),
              LiteWeapon.doppieLame,
              time,
              hero: LiteHero.assassino,
              sprites: _heroSprites,
              stride: clone.stride,
              animationLead: animationLead,
              aiming: aimed * side,
              moving: clone.stride.speed > .1,
              dashing: clone.stride.speed > 9,
              preparingAttack: clone.preparingPose > 0,
              releaseAge: clone.swing > 0 ? .11 : null,
              clone: true,
              phantom: veiled,
            ),
            pigment: Paint()
              ..color = Color(veiled || sneaking ? 0x54ffffff : 0xa4ffffff),
          ),
        ));
        continue;
      }
      if (veiled) continue;
      if (clone.forgedWeapon) {
        jobs.add((at.dy, () => _paintForgedWeapon(canvas, clone, at, time)));
        continue;
      }
      final companion = clone.companion;
      if (clone.burrowDestination case final target? when clone.burrowing) {
        _paintPetDivoramituTrail(canvas, at, _offset(target), time);
        continue;
      }
      if (clone.hp > 0 && !sneaking) {
        _paintTimedConditions(canvas, at, clone.conditions);
      }
      if (clone.corrupted) {
        _oval(
          canvas,
          at,
          .88,
          .37,
          const Color(0x44ac314c),
          stroke: const Color(0xffdc5364),
          strokeWidth: .034,
        );
      }
      final guestOwned = clone.ownerId > 0;
      final owner = guestOwned
          ? run.coopFighters
                .where((fighter) => fighter.id == clone.ownerId)
                .firstOrNull
          : null;
      final hire = clone is LiteCoopFighter && clone.hired ? clone : null;
      final cloneHero = hire?.hero ?? (clone.summoned
          ? LiteHero.duplicatore
          : owner?.hero ?? (guestOwned ? LiteHero.duplicatore : run.hero));
      final cloneLook = hire != null || clone.summoned
          ? oculumLiteDefaultAppearance(cloneHero)
          : guestOwned
          ? guestAppearances[owner?.account] ??
                oculumLiteDefaultAppearance(cloneHero)
          : appearance;
      jobs.add((
        at.dy,
        () {
          _shadow(canvas, at, .49, .20, alpha: .36);
          final direction = _offset(hire?.weaponAim ?? clone.poseAim);
          final side = direction.dx < 0 ? -1.0 : 1.0;
          final scale = switch (companion) {
            LiteCompanion.granScostumato => 1.19,
            LiteCompanion.divoramituMini => .58,
            LiteCompanion.saldino || LiteCompanion.frammentoLapysrieth => .59,
            LiteCompanion.armadilloCompagno ||
            LiteCompanion.moscaCompagna => .72,
            _ => .89,
          };
          final hireOpen = hire != null && run.openScene?.actorId == hire.id
              ? run.openScene!.progress(lead: animationLead) * LiteOpenScene.duration
              : -1.0;
          final defense = sneaking ? null : clone.guardVisual;
          final hireDirection = hire != null && companion == null
              ? _evasoreDirectionInk(
                  hero: hire.hero,
                  weapon: hire.weapon,
                  look: cloneLook,
                  stride: hire.stride,
                  facing: hire.playableFacing,
                  openAge: hireOpen,
                  neutral: hire.hp > 0 &&
                      !hire.fallen &&
                      !hire.preparingAttack &&
                      !hire.blocking &&
                      !hire.reloading &&
                      !hire.clashDashing &&
                      !run.openProtects(hire.id) &&
                      !run.briganteTrapMoving(hire.id) &&
                      hire.burstRemaining <= 0 &&
                      hire.attackCooldown <= 0 &&
                      hire.weaponReleaseAge(time) == null &&
                      playerImpacts[hire.id] == null &&
                      casts[hire.id] == null &&
                      hire.mimic == null &&
                      run.fusedWeapon(hire) == null,
                )
              : null;
          _actor(
            canvas,
            at,
            (hireDirection == null ? side : 1.0) * scale,
            scale * _guardCompression(defense),
            () {
              if (hireDirection case (final atlas, final heading)) {
                _paintEightCelInk(canvas, atlas, heading.index, 2.28);
                return;
              }
              if (LiteErrato.forCompanion(companion) case final wrong?) {
                if (_heroSprites.erratoMotion case final atlas?) {
                  _paintErratoMotion(
                    canvas,
                    atlas,
                    wrong,
                    clone.stride,
                    time,
                    casting: clone.swing > 0 || clone.preparingPose > 0,
                    fallen: clone.fallen,
                    ward: clone.erratoWard,
                  );
                  return;
                }
              }
              if (companion != null) {
                if (companion.wildRecruitable &&
                    _heroSprites.bestiary[companion.sprite] != null) {
                  final kind = companion.sprite;
                  _paintBestiaryBody(
                    canvas,
                    _heroSprites.bestiary[kind]!,
                    kind,
                    clone.stride,
                    time,
                    animationLead,
                    fallen: clone.fallen,
                    dashing: kind.armoredArmadillo && clone.swing > .18,
                    striking: clone.swing > 0,
                    quiet: sneaking,
                  );
                  return;
                }
                if (_RosterMotion.forEnemy(companion.sprite)
                    case final motion?) {
                  if (_paintRosterMotion(
                        canvas,
                        _heroSprites.rosterMotion,
                        motion,
                        height: _enemyHeight(companion.sprite),
                        stride: clone.stride,
                        lead: animationLead,
                        sprintSpeed: companion.sprite.speed * .84,
                        down: clone.fallen,
                        dashing: false,
                        charging: clone.preparingPose > 0,
                        striking: clone.swing > 0,
                      ) !=
                      null) {
                    return;
                  }
                  if (_paintLegacyRosterCreature(
                    canvas,
                    _heroSprites,
                    motion,
                    height: _enemyHeight(companion.sprite),
                    time: time,
                    stride: clone.stride,
                    fallen: clone.fallen,
                    charging: clone.preparingPose > 0,
                    strike: clone.swing,
                  )) {
                    return;
                  }
                }
                if (companion == LiteCompanion.bunnys) {
                  _paintBunnys(
                    canvas,
                    dropImages[OculumLiteArena.bunnysArt]?.image,
                    dropImages[OculumLiteArena.bunnysGait]?.image,
                    clone.stride,
                    animationLead,
                    time,
                    fallen: clone.hp <= 0,
                    casting: clone.preparingPose > 0,
                  );
                  return;
                }
                if (companion.isSkeleton) {
                  final art = newActors;
                  if (art == null) {
                    _paintSkeleton(canvas, clone, weapons[clone.weapon], time);
                  } else {
                    _paintPlagueSkeleton(
                      canvas,
                      art,
                      clone,
                      time,
                      animationLead,
                    );
                  }
                  return;
                }
                if (dropImages[OculumLiteArena.solarGaits]?.image
                    case final atlas?
                    when companion.sprite == LiteEnemyKind.guardiaSolare ||
                        companion.sprite == LiteEnemyKind.eliteSolare) {
                  final finish = _RosterFinisher.forEnemy(companion.sprite)!;
                  if (_paintRosterFinish(
                    canvas,
                    _heroSprites.rosterFinish,
                    finish,
                    height: finish.height(hero: false),
                    fallen: clone.fallen,
                    charge: clone.preparingPose > 0
                        ? clone.preparingPose
                        : null,
                  )) {
                    return;
                  }
                  if (clone.hp > 0 &&
                      clone.swing <= 0 &&
                      _paintSolarMarch(
                        canvas,
                        _heroSprites.rosterFinish,
                        elite: companion.sprite == LiteEnemyKind.eliteSolare,
                        stride: clone.stride,
                        lead: animationLead,
                        sprintSpeed: companion.sprite.speed * .94,
                      )) {
                    return;
                  }
                  _paintCreatureGait(
                    canvas,
                    atlas,
                    companion.sprite == LiteEnemyKind.guardiaSolare ? 0 : 4,
                    clone.stride,
                    animationLead,
                    fallen: clone.hp <= 0,
                    winding: clone.preparingPose > 0,
                    striking: clone.swing > 0,
                    dashing: false,
                    dashFrame: true,
                  );
                  return;
                }
                if (_solarRow(companion.sprite) case final row?
                    when solarArt != null) {
                  if (clone.fallen) canvas.rotate(1.20);
                  _solarActor(
                    canvas,
                    solarArt!,
                    row,
                    animationLead,
                    clone.stride,
                    clone.preparingPose,
                    clone.swing,
                    0,
                  );
                  return;
                }
                if (dropImages[OculumLiteArena.devilGait]?.image
                    case final atlas?
                    when companion.sprite == LiteEnemyKind.diavolo) {
                  _paintAuthoredGait(
                    canvas,
                    atlas,
                    clone.stride,
                    animationLead,
                    fallen: clone.hp <= 0,
                    dashing: false,
                    windup: clone.preparingPose > 0,
                    striking: clone.swing > 0,
                    height: 2.95,
                  );
                  return;
                }
                if (companion == LiteCompanion.divoramituMini &&
                    dropImages[OculumLiteArena.divoramituGait]?.image != null) {
                  _paintDivoramitu(
                    canvas,
                    dropImages[OculumLiteArena.divoramituGait]!.image,
                    clone.stride,
                    animationLead,
                    juvenile: true,
                    striking: clone.swing > 0,
                    fallen: clone.hp <= 0,
                  );
                  return;
                }
                if (dropImages[OculumLiteArena.golemGait]?.image
                    case final atlas?
                    when companion.sprite == LiteEnemyKind.costrutto) {
                  _paintAuthoredGait(
                    canvas,
                    atlas,
                    clone.stride,
                    animationLead,
                    fallen: clone.hp <= 0,
                    dashing: false,
                    windup: clone.preparingPose > 0,
                    striking: clone.swing > 0,
                    height: 2.8,
                  );
                  return;
                }
                if (dropImages[OculumLiteArena.lesserDemons]?.image
                    case final atlas?
                    when companion.sprite == LiteEnemyKind.demoneMinore ||
                        companion.sprite == LiteEnemyKind.demoneIntermedio) {
                  _paintCreatureGait(
                    canvas,
                    atlas,
                    companion.sprite == LiteEnemyKind.demoneMinore ? 0 : 4,
                    clone.stride,
                    animationLead,
                    fallen: clone.hp <= 0,
                    winding: clone.preparingPose > 0,
                    striking: clone.swing > 0,
                    dashing: false,
                  );
                  return;
                }
                if (_heroSprites.bestiary[companion.sprite] case final atlas?
                    when _forestPosteaMotionArt.containsKey(companion.sprite)) {
                  _paintForestPosteaMotion(
                    canvas,
                    atlas,
                    companion.sprite,
                    clone.stride,
                    time,
                    animationLead,
                    fallen: clone.fallen,
                    dashing: clone.petDashing,
                    winding: clone.preparingPose > 0,
                    striking: clone.swing > 0,
                  );
                  return;
                }
                if (dropImages[OculumLiteArena.posteaGaits]?.image
                    case final atlas?
                    when companion.sprite == LiteEnemyKind.dronePostea ||
                        companion.sprite == LiteEnemyKind.ragnoSaldatore) {
                  final spider = companion.sprite == LiteEnemyKind.ragnoSaldatore;
                  _paintCreatureGait(
                    canvas,
                    atlas,
                    spider ? 0 : 4,
                    clone.stride,
                    animationLead,
                    fallen: clone.hp <= 0,
                    winding: clone.preparingPose > 0,
                    striking: clone.swing > 0,
                    dashing: spider && clone.petDashing,
                    height: spider ? 2.68 : 2.64,
                  );
                  return;
                }
                final demon = _infernalRow(companion.sprite);
                if (demon != null && infernalArt != null) {
                  if (clone.fallen) canvas.rotate(1.20);
                  _solarActor(
                    canvas,
                    infernalArt!,
                    demon,
                    animationLead,
                    clone.stride,
                    clone.preparingPose,
                    clone.swing,
                    0,
                    columns: 6,
                  );
                  return;
                }
                final isWolf = companion == LiteCompanion.lupoAlleato;
                if (isWolf) {
                  canvas.saveLayer(
                    const Rect.fromLTWH(-2.5, -3, 5, 4),
                    Paint()
                      ..colorFilter = const ColorFilter.mode(
                        Color(0xb548c176),
                        BlendMode.srcATop,
                      ),
                  );
                }
                final nightRow = _nightEnemyRow(companion.sprite);
                if (nightActors != null && nightRow != null) {
                  _newActor(
                    canvas,
                    nightActors!,
                    nightRow,
                    _newFrame(
                      clone.stride,
                      animationLead,
                      hitting: clone.swing > 0,
                    ),
                    height: _enemyHeight(companion.sprite),
                    stride: clone.stride,
                    animationLead: animationLead,
                    species: companion.sprite,
                    strike: clone.swing,
                    fallen: clone.fallen,
                  );
                  if (isWolf) canvas.restore();
                  return;
                }
                if (isWolf) {
                  _enemy(
                    canvas,
                    companion.sprite,
                    fallen: clone.fallen,
                    time: time,
                    cannonRaised: false,
                  );
                  canvas.restore();
                  return;
                }
                final row = _newCreatureRow(companion.sprite);
                if (newActors != null && row != null) {
                  _newActor(
                    canvas,
                    newActors!,
                    row,
                    _newFrame(
                      clone.stride,
                      animationLead,
                      hitting: clone.swing > 0,
                    ),
                    height: _enemyHeight(companion.sprite) * .78,
                    stride: clone.stride,
                    animationLead: animationLead,
                    species: companion.sprite,
                    strike: math.max(0, clone.swing - animationLead),
                    fallen: clone.fallen,
                  );
                  return;
                }
                final atlas = _usesPosteaAtlas(companion.sprite)
                    ? posteaMonsters
                    : monsters;
                if (atlas == null ||
                    !_paintMonster(
                      canvas,
                      atlas,
                      companion.sprite,
                      clone.id,
                      clone.stride,
                      time,
                      animationLead,
                      fallen: clone.fallen,
                      banditGaits: banditGaits,
                      strike: clone.swing,
                      windup:
                          companion == LiteCompanion.granScostumato &&
                              clone.swing > 0
                          ? .12
                          : null,
                    )) {
                  _enemy(
                    canvas,
                    companion.sprite,
                    fallen: clone.fallen,
                    time: time,
                    cannonRaised: false,
                  );
                }
                return;
              }
              _hero(
                canvas,
                cloneLook,
                clone.weapon,
                time + at.dx * .3,
                hero: cloneHero,
                sprites: _heroSprites,
                night: hire?.night,
                preparingTalent: hire?.springPunchActive == true,
                springRemaining: hire?.springPoseRemaining ?? 0,
                punchPose: hire?.banditPunchPose ?? 0,
                dashing: (hire?.burstRemaining ?? 0) > 0 ||
                    run.briganteTrapMoving(clone.id),
                preparingAttack: hire?.preparingAttack == true,
                releaseAge: hire?.weaponReleaseAge(time),
                openAge: hireOpen,
                poseArt: _poses(cloneLook),
                heads: _heads(cloneLook),
                gearArt: weapons[clone.weapon],
                figureArt:
                    hire == null && !guestOwned && _hasDefaultAppearance(cloneLook, cloneHero)
                    ? heroFrames
                    : null,
                clone: hire == null,
                fallen: clone.fallen,
                moving: clone.stride.strength > .05,
                stride: clone.stride,
                animationLead: animationLead,
                aiming: direction * side,
                front: direction.dy >= -.25,
                attackElapsed: clone.swing > 0 ? .23 - clone.swing : null,
              );
            },
            pigment: sneaking
                ? (Paint()..color = const Color(0x89ffffff))
                : null,
          );
          if (defense != null) _paintBlockGuard(canvas, at, defense, scale: scale);
          if ((companion != null || clone.summoned || hire != null) && !clone.fallen) {
            _oval(
              canvas,
              at,
              .54,
              .18,
              const Color(0x0f94cbab),
              stroke: const Color(0xff87d6b0),
              strokeWidth: .038,
            );
            final bar =
                at -
                Offset(
                  0,
                  (companion == null ? 2.18 : _enemyHeight(companion.sprite)) *
                          scale +
                      .27,
                );
            _health(
              canvas,
              bar,
              clone.hp / clone.maxHp,
              .78,
              _LifeBarRole.ally,
            );
            final rank = TextPainter(
              text: TextSpan(
                text: 'Lv ${clone.level}',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: .26,
                  fontWeight: FontWeight.w600,
                  color: Color(0xffc6eccc),
                  shadows: [Shadow(color: Color(0xff161218), blurRadius: .12)],
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout();
            rank.paint(canvas, bar - Offset(rank.width / 2, .40));
            rank.dispose();
          }
          if (clone.down) {
            final height = at - const Offset(0, .68);
            final ink = Paint()
              ..color = _active
              ..strokeCap = StrokeCap.round
              ..strokeWidth = .055;
            canvas.drawLine(
              height - const Offset(.12, 0),
              height + const Offset(.12, 0),
              ink,
            );
            canvas.drawLine(
              height - const Offset(0, .12),
              height + const Offset(0, .12),
              ink,
            );
          }
        },
      ));
    }
    final cardboard = dropImages[OculumLiteArena.assassinBox]?.image;
    final idleScenes = dropImages[OculumLiteArena.idleScenes]?.image;
    for (final fighter in run.coopFighters) {
      final at = _offset(fighter.position);
      if (!visible.contains(at) || masked(fighter.position)) continue;
      if (run.ghostStatus(fighter) case final ghost?) {
        if (run.ghostPossessionStatus(fighter)?.controlling == true) continue;
        jobs.add((
          at.dy,
          () =>
              _paintCoopGhost(canvas, this, ghost, at, time, fighter: fighter),
        ));
        continue;
      }
      if (fighter.assassinBoxActive ||
          run.idleSceneAge(fighter.id) != null &&
              fighter.hero == LiteHero.assassino &&
              fighter.weapon == LiteWeapon.pistolaRicognitore &&
              cardboard != null) {
        jobs.add((
          at.dy,
          () {
            if (fighter.assassinBoxActive) {
              _paintAssassinBush(canvas, run.disguiseBushKind, at);
            } else {
              _paintAssassinBox(
                canvas,
                cardboard!,
                at,
                fighter.stride,
                time,
                inBush: run.bushAt(fighter.position) != null,
              );
            }
          },
        ));
        continue;
      }
      if (run.idleAssassinInvisible(fighter.id) &&
          fighter.id != followedFighterId)
        continue;
      if (fighter.hp > 0) _paintTimedConditions(canvas, at, fighter.conditions);
      final direction = _offset(fighter.weaponAim);
      final phase = fighter.hero == LiteHero.evasore
          ? _activePhase(run.burstTraceFor(fighter.id), time)
          : null;
      final growth = fighter.plagueForm
          ? _plagueGrowth(fighter.plagueSeconds, fighter.openGrade)
          : 0.0;
      final poseDirection = phase == null ? direction : _offset(phase.direction);
      final side = _phaseFacing(phase, direction.dx < 0 ? -1.0 : 1.0);
      jobs.add((
        at.dy,
        () {
          _shadow(
            canvas,
            at,
            .54 + growth * .29,
            .23 + growth * .08,
            alpha: phase != null
                ? .31
                : fighter.connected
                ? .58
                : .33,
          );
          if (fighter.plagueForm && fighter.plagueSeconds < .26) {
            _paintCorvineFeathers(
              canvas,
              at,
              .26 - fighter.plagueSeconds,
              closing: true,
            );
          }
          _paintOpenPulse(
            canvas,
            at,
            fighter.hero,
            fighter.openCooldown,
            fighter.openGrade,
          );
          _paintInkFinish(
            canvas,
            at,
            guestAppearances[fighter.account]?.inkFinish ??
                LiteInkFinish.canonica,
            fighter.stride.strength,
          );
          final defense = fighter.guardVisual;
          final standard =
              guestAppearances[fighter.account] ??
              oculumLiteDefaultAppearance(fighter.hero);
          final releaseAge = fighter.weaponReleaseAge(time);
          final archer = _evasoreDirectionInk(
            hero: fighter.hero,
            weapon: fighter.weapon,
            look: standard,
            stride: fighter.stride,
            facing: fighter.playableFacing,
            openAge: LiteRun.openRecoveryFor(fighter.openGrade) -
                fighter.openCooldown,
            neutral: fighter.hp > 0 &&
                phase == null &&
                fighter.burstRemaining <= 0 &&
                !run.openProtects(fighter.id) &&
                !run.briganteTrapMoving(fighter.id) &&
                !fighter.preparingAttack &&
                fighter.attackCooldown <= 0 &&
                !fighter.reloading &&
                !fighter.blocking &&
                fighter.rescueStatus == null &&
                fighter.rescuedAge(time) == null &&
                fighter.mimic == null &&
                releaseAge == null &&
                playerImpacts[fighter.id] == null &&
                casts[fighter.id] == null &&
                run.fusedWeapon(fighter) == null,
          );
          _actor(
            canvas,
            at - Offset(0, run.banditAirborne(fighter.id)),
            archer == null ? side : 1,
            _guardCompression(defense),
            () {
              final idleAge = run.idleSceneAge(fighter.id);
              if (_paintIdleScene(
                canvas,
                idleScenes,
                fighter.hero,
                fighter.weapon,
                idleAge,
                _heroSprites.fauna,
              ))
                return;
              _applyPlayablePose(
                canvas,
                fighter.hero,
                fighter.weapon,
                time,
                fighter.stride,
                down: fighter.hp <= 0,
                phasing: phase != null,
                blocking: fighter.blocking,
                impact: playerImpacts[fighter.id],
                cast: casts[fighter.id],
                rescue: fighter.rescueStatus,
                riseAge: fighter.rescuedAge(time),
                openAge:
                    LiteRun.openRecoveryFor(fighter.openGrade) -
                    fighter.openCooldown,
                releaseAge: releaseAge,
                windup: fighter.weaponWindup,
                compact: fighter.plagueForm || (fighter.night.bat > 0),
              );
              if (archer case (final atlas, final heading)) {
                _paintEightCelInk(canvas, atlas, heading.index, 2.28);
                return;
              }
              // The Duplicator has a weapon-pose atlas with its own foot
              // animation; the old running strip would swap body and loadout.
              final starterStrip = fighter.hero == LiteHero.evasore
                  ? _heroSprites.evasore
                  : null;
              final corePose = _CoreHeroMotion.forHero(
                fighter.hero, fighter.weapon, standard, growth,
              );
              final fused = run.fusedWeapon(fighter);
              int? starterFrame;
              if (starterStrip != null && fighter.hp > 0 &&
                  !_usesStareyesHandRig(fighter.hero, fighter.weapon, fused) &&
                  _heroSprites.coreMotion[corePose] == null &&
                  _hasDefaultAppearance(standard, fighter.hero)) {
                if (phase != null && fighter.hero == LiteHero.evasore) {
                  starterFrame = 3;
                } else if (phase == null && fighter.isMoving &&
                    fighter.rescueStatus == null && !fighter.preparingAttack &&
                    fighter.cooldown <= 0) {
                  starterFrame = _motionFrame(fighter.stride, animationLead);
                }
              }
              if (starterStrip != null && starterFrame != null) {
                _heroFrame(
                  canvas,
                  starterStrip,
                  fighter.weapon,
                  fighter.stride,
                  starterFrame,
                  standard.accent,
                  weapons[fighter.weapon],
                  animationLead,
                  chakramAway: run.chakramInFlight(fighter),
                );
                return;
              }
              _hero(
                canvas,
                standard,
                fighter.weapon,
                time,
                hero: fighter.hero,
                playable: true,
                sprites: _heroSprites,
                figureArt:
                    fighter.hero == LiteHero.evasore &&
                        _hasDefaultAppearance(standard, fighter.hero)
                    ? _heroSprites.evasore
                    : null,
                giant: fighter.plagueForm,
                plagueGrowth: growth,
                dashing: fighter.burstRemaining > 0 ||
                    run.briganteTrapMoving(fighter.id),
                dashRemaining: fighter.burstRemaining,
                mimic: fighter.mimic,
                night: fighter.night,
                preparingTalent: fighter.springPunchActive,
                springRemaining: fighter.springPoseRemaining,
                actorIdleAge: idleAge,
                briganteOpen: run.briganteOpenRemaining(fighter) > 0,
                punchPose: fighter.banditPunchPose,
                poseArt: _poses(standard),
                heads: _heads(standard),
                gearArt: weapons[fighter.weapon],
                fusedWeapon: fused,
                stareyesArt: weapons[LiteWeapon.stareyes],
                blocking: fighter.blocking,
                chakramAway: run.chakramInFlight(fighter),
                fallen: fighter.hp <= 0,
                fallAge: run.finished
                    ? null
                    : _impactAge(playerImpacts[fighter.id], time),
                aiming: poseDirection * side,
                front: poseDirection.dy >= -.25,
                moving: fighter.isMoving,
                stride: fighter.stride,
                animationLead: animationLead,
                preparingAttack: fighter.preparingAttack,
                releaseAge: releaseAge,
                openAge:
                    LiteRun.openRecoveryFor(fighter.openGrade) -
                    fighter.openCooldown,
                attackElapsed: _playedAttackElapsed(
                  fighter.weapon,
                  fighter.weaponWindup,
                  releaseAge,
                ),
              );
            },
            pigment: _concealedHeroPigment(
              _heroLivery(fighter.hero, standard.inkFinish),
              run.bushAt(fighter.position) != null,
              veil: veiled || run.idleAssassinInvisible(fighter.id) ||
                  run.stillnessRingInvisible(fighter.id),
            ),
            phasePose: phase != null,
          );
          if (defense != null) {
            _paintBlockGuard(canvas, at - Offset(0, run.banditAirborne(fighter.id)), defense);
          }
          _health(
            canvas,
            at - Offset(0, 2.45 + growth * 1.08),
            fighter.hp / fighter.maxHp,
            1,
            _LifeBarRole.playerSeats[run.coopPlayerSeat(fighter)],
          );
        },
      ));
    }
    if (hostGhost case final ghost?) {
      if (!masked(run.position) &&
          run.ghostPossessionStatus()?.controlling != true) {
        jobs.add((
          player.dy,
          () => _paintCoopGhost(canvas, this, ghost, player, time),
        ));
      }
    } else {
      final plagueGrowth = run.plagueForm
          ? _plagueGrowth(run.plagueSeconds, run.openGrade)
          : 0.0;
      final phase = run.hero == LiteHero.evasore
          ? _activePhase(run.burstTraceFor(0), time)
          : null;
      final poseDirection = phase == null ? weaponAim : _offset(phase.direction);
      final poseFacing = _phaseFacing(phase, facing);
      _shadow(
        canvas,
        player,
        .56 + plagueGrowth * .29,
        .23 + plagueGrowth * .08,
        alpha: run.intangible ? .24 : .65,
      );
      if (run.plagueForm && run.plagueSeconds < .26) {
        _paintCorvineFeathers(
          canvas,
          player,
          .26 - run.plagueSeconds,
          closing: true,
        );
      }
      _paintProtection(canvas, player, run.hitProtectionRemaining);
      _paintOpenPulse(
        canvas,
        player,
        run.hero,
        run.openCooldown,
        run.openGrade,
      );
      _paintInkFinish(
        canvas,
        player,
        appearance.inkFinish,
        run.stride.strength,
      );
      if (!masked(run.position))
        jobs.add((
          player.dy,
          () {
            if (run.assassinBoxActive) {
              _paintAssassinBush(canvas, run.disguiseBushKind, player);
              return;
            }
            if (run.hero == LiteHero.assassino &&
                run.weapon == LiteWeapon.pistolaRicognitore &&
                run.idleSceneAge(0) != null &&
                cardboard != null) {
              _paintAssassinBox(
                canvas,
                cardboard,
                player,
                run.stride,
                time,
                inBush: run.bushAt(run.position) != null,
              );
              return;
            }
            if (run.idleAssassinInvisible(0) && followedFighterId != null)
              return;
            final defense = run.guardVisual;
            final archer = _evasoreDirectionInk(
              hero: run.hero,
              weapon: run.weapon,
              look: appearance,
              stride: run.stride,
              facing: run.playableFacing,
              openAge: LiteRun.openRecoveryFor(run.openGrade) - run.openCooldown,
              neutral: !run.dead &&
                  !run.hostDown &&
                  phase == null &&
                  !run.intangible &&
                  run.burstRemaining <= 0 &&
                  !run.openProtects(0) &&
                  !run.briganteTrapMoving(0) &&
                  !run.preparingAttack &&
                  run.attackCooldown <= 0 &&
                  !run.reloading &&
                  !run.blocking &&
                  !run.rescuing &&
                  run.rescuedAge(time) == null &&
                  run.mimic == null &&
                  run.weaponReleaseAge(time) == null &&
                  playerImpacts[0] == null &&
                  casts[0] == null &&
                  run.fusedWeapon() == null,
            );
            _paintTimedConditions(canvas, player, run.conditions);
            _actor(
              canvas,
              player - Offset(0, run.banditAirborne()),
              archer == null ? poseFacing : 1,
              _guardCompression(defense),
              () {
                if (_paintIdleScene(
                  canvas,
                  idleScenes,
                  run.hero,
                  run.weapon,
                  run.idleSceneAge(0),
                  _heroSprites.fauna,
                ))
                  return;
                final secondBladeAge = run.secondBladeReleaseAge(time);
                final releaseAge = secondBladeAge ?? run.weaponReleaseAge(time);
                _applyPlayablePose(
                  canvas,
                  run.hero,
                  run.weapon,
                  time,
                  run.stride,
                  down: run.dead || run.hostDown,
                  phasing: phase != null || run.intangible,
                  blocking: run.blocking,
                  impact: playerImpacts[0],
                  cast: casts[0],
                  rescue: run.rescueStatus,
                  riseAge: run.rescuedAge(time),
                  openAge:
                      LiteRun.openRecoveryFor(run.openGrade) - run.openCooldown,
                  releaseAge: releaseAge,
                  windup: run.weaponWindup,
                  bladeReturn: secondBladeAge != null,
                  compact: run.plagueForm || run.night.bat > 0,
                );
                if (archer case (final atlas, final heading)) {
                  _paintEightCelInk(canvas, atlas, heading.index, 2.28);
                  return;
                }
                final strip = heroFrames;
                final corePose = _CoreHeroMotion.forHero(
                  run.hero, run.weapon, appearance, plagueGrowth,
                );
                final fused = run.fusedWeapon();
                final spriteFrame =
                    strip != null && _heroSprites.coreMotion[corePose] == null &&
                        !_usesStareyesHandRig(run.hero, run.weapon, fused) &&
                        _hasDefaultAppearance(appearance, run.hero)
                    ? (phase != null && !run.dead && !run.hostDown
                          ? 3
                          : _hostMotionFrame(run, animationLead))
                    : null;
                if (strip != null && spriteFrame != null) {
                  _heroFrame(
                    canvas,
                    strip,
                    run.weapon,
                    run.stride,
                    spriteFrame,
                    appearance.accent,
                    weapons[run.weapon],
                    animationLead,
                    chakramAway: run.chakramInFlight(),
                  );
                  return;
                }
                _hero(
                  canvas,
                  appearance,
                  run.weapon,
                  time,
                  hero: run.hero,
                  playable: true,
                  sprites: _heroSprites,
                  giant: run.plagueForm,
                  plagueGrowth: plagueGrowth,
                  mimic: run.mimic,
                  night: run.night,
                  preparingTalent: run.springPunchActive,
                  springRemaining: run.springPoseRemaining,
                  actorIdleAge: run.idleSceneAge(0),
                  briganteOpen: run.briganteOpenRemaining() > 0,
                  punchPose: run.banditPunchPose,
                  poseArt: _poses(appearance),
                  heads: _heads(appearance),
                  gearArt: weapons[run.weapon],
                  fusedWeapon: fused,
                  stareyesArt: weapons[LiteWeapon.stareyes],
                  blocking: run.blocking,
                  chakramAway: run.chakramInFlight(),
                  figureArt: _hasDefaultAppearance(appearance, run.hero)
                      ? heroFrames
                      : null,
                  phantom: phase == null && run.intangible,
                  dashing: run.burstRemaining > 0 || run.clashDashing ||
                      run.briganteTrapMoving(0),
                  dashRemaining: run.burstRemaining,
                  fallen: run.dead || run.hostDown,
                  fallAge: run.finished
                      ? null
                      : _impactAge(playerImpacts[0], time),
                  aiming: poseDirection * poseFacing,
                  front: poseDirection.dy >= -.25,
                  moving: run.isMoving,
                  stride: run.stride,
                  animationLead: animationLead,
                  preparingAttack: run.preparingAttack,
                  releaseAge: releaseAge,
                  openAge:
                      LiteRun.openRecoveryFor(run.openGrade) - run.openCooldown,
                  attackElapsed: _playedAttackElapsed(
                    run.weapon,
                    run.weaponWindup,
                    releaseAge,
                  ),
                );
              },
              pigment: _concealedHeroPigment(
                _heroLivery(run.hero, appearance.inkFinish),
                run.bushAt(run.position) != null,
                veil: veiled || run.idleAssassinInvisible(0) ||
                    run.stillnessRingInvisible(0),
              ),
              phasePose: phase != null,
            );
            if (defense != null) {
              _paintBlockGuard(canvas, player - Offset(0, run.banditAirborne()), defense);
            }
            if (run.playerCount > 1) {
              _health(
                canvas,
                player - Offset(0, 2.45 + plagueGrowth * 1.08),
                run.hp / run.maxHp,
                1,
                _LifeBarRole.playerSeats[0],
              );
            }
          },
        ));
    }
    if (hiresSight != null) {
      for (final detail in hiresSight.hiddenDetails) {
        final at = _offset(detail.center);
        if (visible.contains(at)) {
          jobs.add((detail.top + detail.height + .01, () => _paintHiresDetail(canvas, detail)));
        }
      }
    }
    jobs.sort((a, b) => a.$1.compareTo(b.$1));
    for (final job in jobs) {
      job.$2();
    }
    jobs.clear();
    if (concealed) _paintBushCoverMark(canvas, _offset(local));
    if (spotting > 0) _paintSpottingWarning(canvas, _offset(local), spotting);
    if (veiled) _paintAssassinVeil(canvas, _offset(local), veil);
    if (hostGhost == null) {
      _paintNightLink(canvas, run, run.night, run.position, time);
    }
    for (final fighter in run.coopFighters) {
      if (run.ghostStatus(fighter) == null) {
        _paintNightLink(canvas, run, fighter.night, fighter.position, time);
      }
    }

    if (beam != null) _paintBeamContact(canvas, beam);
    if (run.weapon == LiteWeapon.scettro && !run.hostDown && !run.dead) {
      _paintStaffOrbit(canvas, player, time);
    }
    for (final fighter in run.coopFighters) {
      final at = _offset(fighter.position);
      if (fighter.weapon == LiteWeapon.scettro &&
          fighter.hp > 0 &&
          fighter.connected &&
          visible.contains(at)) {
        _paintStaffOrbit(canvas, at, time);
      }
    }
    for (final enemy in run.enemies) {
      final at = _offset(enemy.position);
      if (!visible.contains(at) || masked(enemy.position)) continue;
      if (enemy.preparingSpheres) {
        _paintVeyrthSphereRing(canvas, enemy, time, animationLead);
      }
      if (enemy.shockSource case final source?
          when enemy.shockRemaining >
              LiteRun.staffShockSlow - LiteRun.staffShockFlash) {
        _paintStaffDischarge(canvas, _offset(source), at, time);
      }
    }
    if (run.banditEscapeRoom == 0 && run.inBanditEscape) {
      _paintBanditRopes(canvas, player, run.banditRopes());
      for (final guest in run.coopFighters) {
        _paintBanditRopes(
          canvas,
          _offset(guest.position),
          run.banditRopes(guest),
        );
      }
    }
    if (hostGhost == null && !run.dead && !run.hostDown && !run.clashDashing) {
      _paintAttackInk(
        canvas,
        player,
        weaponAim,
        run.techniqueWeapon(),
        releaseAge: run.weaponReleaseAge(time),
        secondBladeAge: run.secondBladeReleaseAge(time),
        windup: run.weaponWindup,
        springAge: run.springPunchActive ? .28 - run.springPoseRemaining : null,
      );
    }
    for (final fighter in run.coopFighters) {
      final at = _offset(fighter.position);
      if (fighter.hp <= 0 ||
          run.ghostStatus(fighter) != null ||
          !visible.contains(at)) {
        continue;
      }
      _paintAttackInk(
        canvas,
        at,
        _offset(fighter.weaponAim),
        run.techniqueWeapon(fighter),
        releaseAge: fighter.weaponReleaseAge(time),
        windup: fighter.weaponWindup,
        springAge: fighter.springPunchActive
            ? .28 - fighter.springPoseRemaining
            : null,
        guest: true,
      );
    }
    for (final ray in run.shadowRays) {
      _paintShadowRay(canvas, ray, time);
    }
    for (final impact in run.combatImpacts) {
      final at = _offset(impact.position);
      final age = time - impact.time;
      if (LiteStormWarning.fromRelease(impact) case final storm?) {
        _paintStormRelease(canvas, storm, age, visible);
        continue;
      }
      if (!visible.contains(at)) continue;
      if (impact.target == LiteImpactTarget.stormRebirth) {
        _paintStormRebirth(canvas, at, age);
        continue;
      }
      if (impact.target == LiteImpactTarget.wardenCannon ||
          impact.target == LiteImpactTarget.wardenSwing) {
        _paintWardenStrike(canvas, impact, time, run.banditCannonRadius);
        continue;
      }
      if (impact.target == LiteImpactTarget.assassinSlash) {
        if (!masked(impact.position)) {
          _paintAssassinSweep(canvas, impact, time, nearSide: true);
        }
        continue;
      }
      if (impact.target == LiteImpactTarget.fissure) continue;
      if (impact.target == LiteImpactTarget.chamberStrike) {
        _paintChamberStrike(canvas, at, impact, time - impact.time);
        continue;
      }
      if (impact.target == LiteImpactTarget.milestoneCast) {
        _paintMilestoneTechnique(canvas, impact, time - impact.time);
        continue;
      }
      if (impact.target == LiteImpactTarget.bestiaryCast) {
        _paintBestiaryCue(canvas, impact, time - impact.time);
        continue;
      }
      if (impact.target == LiteImpactTarget.bellResonance) {
        final age = ((time - impact.time) / .46).clamp(0.0, 1.0);
        if (age < 1 && !masked(impact.position)) {
          final brush = Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = .035
            ..color = const Color(0xffedbc7d).withValues(alpha: 1 - age);
          final ring = Rect.fromCenter(
            center: at - const Offset(0, .44),
            width: .88 + age * 1.04,
            height: .31 + age * .33,
          );
          canvas.drawArc(ring, .05, 2.65, false, brush);
          canvas.drawArc(ring.deflate(.061), 3.23, 2.67, false, brush);
        }
        continue;
      }
      if (impact.target == LiteImpactTarget.frontierCast) {
        _paintFrontierCast(canvas, impact, time - impact.time);
        continue;
      }
      if (impact.target == LiteImpactTarget.irideHeal) {
        _paintIrideHeal(canvas, at, impact, time - impact.time);
        continue;
      }
      if (impact.target == LiteImpactTarget.bunnysHeal) {
        _paintBunnysHeal(canvas, at, impact, time - impact.time);
        continue;
      }
      if (impact.target == LiteImpactTarget.materiaDodge) {
        _paintMateriaDodge(canvas, at, time - impact.time);
        continue;
      }
      if (impact.target == LiteImpactTarget.fiveFlames) {
        final age = time - impact.time;
        if (age >= 0 && age < .64) {
          _paintInfernalCrown(canvas, at, time, 1 - age / .64);
        }
        continue;
      }
      if (impact.target == LiteImpactTarget.fusionStrike) {
        _paintFusionWeaponInk(canvas, impact, time - impact.time);
        continue;
      }
      if (impact.target == LiteImpactTarget.artCast) {
        _paintArtCast(canvas, impact, time - impact.time);
        continue;
      }
      if (impact.target == LiteImpactTarget.emberRebirth &&
          impact.end != null) {
        _paintEmberRebirth(
          canvas,
          _offset(impact.position),
          _offset(impact.end!),
          time - impact.time,
        );
        continue;
      }
      if (impact.target == LiteImpactTarget.explosion) {
        _bombBurst(canvas, at, time - impact.time);
        continue;
      }
      if (impact.target == LiteImpactTarget.scientistShock && impact.end != null) {
        if (!masked(impact.position)) {
          _paintScientistImpact(canvas, at, impact.position.distanceTo(impact.end!), time - impact.time);
        }
        continue;
      }
      if (impact.target == LiteImpactTarget.clash ||
          impact.target == LiteImpactTarget.verdict) {
        _collisionBurst(
          canvas,
          at,
          time - impact.time,
          verdict: impact.target == LiteImpactTarget.verdict,
        );
      } else {
        _paintHitInk(canvas, at, impact, time - impact.time);
      }
    }
    for (final projectile in run.projectiles) {
      if (projectile.age < 0 || masked(projectile.position)) continue;
      if (visible.contains(_offset(projectile.position))) {
        if (projectile.isMegaPolloEgg && projectile.eggFuse != null) {
          _paintMegaPolloEggWarning(
            canvas,
            _offset(projectile.position),
            const Color(0xfff78263),
            urgency: 1 - (projectile.eggFuse! / .9).clamp(0, 1),
          );
        }
        var finish = LiteInkFinish.canonica;
        if (projectile.kind == LiteProjectileKind.posteaRay ||
            projectile.kind == LiteProjectileKind.posteaEgg) {
          final owner = projectile.sourceCloneId;
          if (owner == null) {
            finish = appearance.inkFinish;
          } else {
            final fighter = run.coopFighters
                .where((fighter) => fighter.id == owner)
                .firstOrNull;
            finish =
                guestAppearances[fighter?.account]?.inkFinish ??
                LiteInkFinish.canonica;
          }
        }
        final relicWeapon = projectile.relicWeapon;
        _projectile(
          canvas,
          projectile,
          finish: finish,
          animationLead: animationLead,
          weaponArt: relicWeapon == null
              ? dropImages[OculumLiteArena.weaponIcons[LiteWeapon.chakram]]
                    ?.image
              : weapons[relicWeapon],
          returnTarget: projectile.returning &&
                  (relicWeapon != null ||
                      projectile.kind == LiteProjectileKind.chakram)
              ? _offset(run.projectileReturnTarget(projectile))
              : null,
        );
      }
    }
    _paintCloudWeatherStrikes(
      canvas,
      run,
      visible,
      reducedMotion: reduceOpenMotion,
    );
    if (!run.dead &&
        !run.hostDown &&
        follow == null &&
        aiming.distanceSquared > 0) {
      _reticle(canvas, player + aiming * 1.75, run.weapon);
    }
    if (showSecretRadar) {
      if (run.secretRadarChamber(fighter: controlled, nearby: true)
          case final room?) {
        final rect = _platformRect(room);
        if (visible.overlaps(rect)) {
          canvas.drawRect(rect, Paint()..color = Colors.black);
          canvas.drawRect(
            rect,
            Paint()
              ..color = const Color(0xff453749)
              ..style = PaintingStyle.stroke
              ..strokeWidth = .075,
          );
        }
      }
    }
    canvas.restore();

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const RadialGradient(
          radius: .86,
          colors: [Color(0x00100d17), Color(0x05100d17), Color(0x9e100d17)],
          stops: [0, .52, 1],
        ).createShader(Offset.zero & size),
    );
    _paintCombatImpacts(canvas, camera, run, followedFighterId);
    _paintCloudWeatherBanner(canvas, size, run, local);
    final localNight = followedFighterId == null
        ? run.night
        : run.coopFighters
              .where((fighter) => fighter.id == followedFighterId)
              .firstOrNull
              ?.night;
    if ((localNight?.mud ?? 0) > 0)
      _paintMudOnScreen(canvas, size, localNight!.mud);
    if (run.openSceneFor(followedFighterId ?? 0) case final scene?) {
      _paintOpenCutscene(canvas, size, camera, this, scene);
    }
  }

  @override
  bool shouldRepaint(_ArenaPaint oldDelegate) => true;
}

void _collisionBurst(
  Canvas canvas,
  Offset at,
  double age, {
  required bool verdict,
}) {
  final phase = age / .53;
  if (phase >= 1) return;
  final fade = (1 - phase) * (1 - phase);
  final color = verdict ? const Color(0xffffda9e) : const Color(0xffffcea4);
  final size = (verdict ? .95 : .47) + phase * (verdict ? .85 : 1.21);
  final ring = Rect.fromCenter(
    center: at,
    width: size * 2,
    height: size * 1.35,
  );
  canvas.drawOval(
    ring,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .04 + fade * .045
      ..color = color.withValues(alpha: fade * .85),
  );
  for (var i = 0; i < 11; i++) {
    final angle = i * 2 * math.pi / 11 + .40;
    final ray = Offset(math.cos(angle), math.sin(angle) * .78);
    final middle = at + ray * (size * (.37 + (i % 3) * .18));
    final flank = Offset(-ray.dy, ray.dx) * (.025 + fade * .035);
    _poly(canvas, [
      middle - ray * (.22 * fade),
      middle + flank,
      middle + ray * (.29 + phase * .17),
      middle - flank,
    ], Color.lerp(color, _ember, (i % 3) * .18)!.withValues(alpha: fade));
  }
  if (phase < .36) {
    _oval(canvas, at, .30, .18, color.withValues(alpha: fade * .74));
  }
}

void _verdictMark(Canvas canvas, Offset at, double windup) {
  final progress = (1 - windup / .76).clamp(0.0, 1.0);
  const size = LiteRun.verdictRadius * 2;
  const gold = Color(0xffffcb86);
  _oval(
    canvas,
    at,
    size,
    size,
    gold.withValues(alpha: .12 + progress * .21),
    stroke: gold,
    strokeWidth: .045,
  );
  _oval(
    canvas,
    at,
    size * progress,
    size * progress,
    gold.withValues(alpha: .18),
    stroke: gold.withValues(alpha: .6),
  );
}

void _paintProtection(Canvas canvas, Offset at, double remaining) {
  if (remaining <= 0) return;
  final oval = Rect.fromCenter(center: at, width: 1.33, height: .56);
  final fraction = remaining / LiteRun.lifeHitProtection;
  canvas.drawOval(
    oval,
    Paint()
      ..color = const Color(0xff181217)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .13,
  );
  canvas.drawArc(
    oval,
    -math.pi / 2,
    math.pi * 2 * fraction,
    false,
    Paint()
      ..color = _sand
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = .069,
  );
}

void _paintCombatImpacts(
  Canvas canvas,
  _ArenaCamera camera,
  LiteRun run,
  int? fighterId,
) {
  if (run.combatImpacts.isEmpty) return;
  final size = camera.size;
  var incomingFlash = 0.0;
  final font = (size.shortestSide * .041).clamp(15.0, 26.0);
  final localMaximum = fighterId == null
      ? run.maxHp
      : run.coopFighters
                .where((fighter) => fighter.id == fighterId)
                .firstOrNull
                ?.maxHp ??
            run.maxHp;
  for (final impact in run.combatImpacts) {
    final age = run.time - impact.time;
    final isMine = fighterId == null
        ? impact.target == LiteImpactTarget.player
        : impact.target == LiteImpactTarget.ally &&
              impact.subjectId == fighterId;
    if (isMine && impact.life > 0) {
      final force = (.19 + impact.life / localMaximum * .85).clamp(.19, .76);
      incomingFlash = math.max(
        incomingFlash,
        force * (1 - age / .34).clamp(0.0, 1.0),
      );
    }
  }
  if (incomingFlash > 0) {
    final bounds = Offset.zero & size;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = RadialGradient(
          radius: .72,
          colors: [
            Colors.transparent,
            const Color(0xffab2438).withValues(alpha: incomingFlash),
          ],
          stops: const [.33, 1],
        ).createShader(bounds),
    );
  }

  if (size.width < 40 || size.height < 32) return;
  final occupiedLabels = <Rect>[];
  final clashAnchors = <Offset>[];
  final clashSpacing = font * 5;
  // Keep the newest feedback closest to its target. Older labels can move
  // without hiding the most recent hit or painting over another label.
  for (final impact in run.combatImpacts.toList().reversed) {
    final at = _offset(impact.position);
    if (!camera.visible.contains(at)) continue;
    final age = run.time - impact.time;
    final progress = (age / LiteRun.combatImpactDuration).clamp(0.0, 1.0);
    final opacity = ((1 - progress) / .35).clamp(0.0, 1.0);
    if (opacity == 0 ||
        impact.target == LiteImpactTarget.verdict ||
        impact.target == LiteImpactTarget.artCast ||
        impact.target == LiteImpactTarget.milestoneCast ||
        impact.target == LiteImpactTarget.fusionStrike ||
        impact.target == LiteImpactTarget.fiveFlames ||
        impact.target == LiteImpactTarget.frontierCast ||
        impact.target == LiteImpactTarget.bellResonance ||
        impact.target == LiteImpactTarget.bestiaryCast ||
        impact.target == LiteImpactTarget.chamberStrike ||
        impact.target == LiteImpactTarget.stormRelease ||
        impact.target == LiteImpactTarget.stormRebirth ||
        impact.target == LiteImpactTarget.fissure ||
        impact.target == LiteImpactTarget.assassinSlash ||
        impact.target == LiteImpactTarget.scientistShock ||
        impact.target == LiteImpactTarget.explosion)
      continue;
    final clash = impact.target == LiteImpactTarget.clash;
    final kind = impact.enemyKind;
    final height = clash
        ? .48
        : kind == null
        ? 1.65
        : _enemyHeight(kind) * _enemyScale(kind);
    final anchor = camera.worldToScreen(at - Offset(0, height + .34));
    if (clash &&
        clashAnchors.any(
          (previous) =>
              (anchor - previous).distanceSquared < clashSpacing * clashSpacing,
        )) {
      continue;
    }
    final centre = Offset(
      anchor.dx + (impact.target == LiteImpactTarget.player ? -12 : 12),
      (anchor.dy - progress * 24).clamp(9.0, size.height - 9),
    );
    final scale = 1 + .22 * (1 - age / .16).clamp(0.0, 1.0);
    final element = impact.element;
    final intangibility = impact.intangibility;
    final elementLabel = element == null ? '' : ' ${element.label}';
    final lifeColor = switch (element) {
      LiteDamageElement.roccia => const Color(0xffe6c19a),
      LiteDamageElement.fango => const Color(0xffe8a586),
      LiteDamageElement.ghiaccio => const Color(0xffafe7ff),
      LiteDamageElement.fulmine => const Color(0xff8bf6f6),
      null => impact.target == LiteImpactTarget.enemy
          ? const Color(0xffffda9b)
          : const Color(0xffff8d89),
    };
    final painted = _impactLabel(
      canvas,
      size,
      centre,
      font * scale,
      opacity,
      occupiedLabels,
      [
        if (clash) ('Clash', _sand),
        if (impact.target == LiteImpactTarget.materiaDodge)
          ('Schivata', const Color(0xffbbdbe6)),
        if (impact.target == LiteImpactTarget.bunnysHeal ||
            impact.target == LiteImpactTarget.irideHeal)
          ('+${_damageLabel(impact.life)}', const Color(0xffa9df8f)),
        if (impact.intangible)
          (
            intangibility != null
                ? 'Intangibile · ${intangibility.label}'
                : 'Intangibile',
            _violet,
          ),
        if (impact.life > 0 &&
            impact.target != LiteImpactTarget.bunnysHeal &&
            impact.target != LiteImpactTarget.irideHeal)
          ('−${_damageLabel(impact.life)}$elementLabel', lifeColor),
        if (impact.shield > 0)
          ('Scudo −${_damageLabel(impact.shield)}', const Color(0xffa2ddfd)),
      ],
    );
    if (clash && painted) clashAnchors.add(anchor);
  }
}

String _damageLabel(double amount) {
  if (amount < .1) return '<0,1';
  final decimal = amount.toStringAsFixed(1);
  return decimal.endsWith('.0')
      ? decimal.substring(0, decimal.length - 2)
      : decimal.replaceFirst('.', ',');
}

bool _impactLabel(
  Canvas canvas,
  Size size,
  Offset centre,
  double height,
  double opacity,
  List<Rect> occupiedLabels,
  List<(String, Color)> parts,
) {
  if (parts.isEmpty) return false;
  final painter = TextPainter(
    text: TextSpan(
      style: TextStyle(
        fontFamily: 'Poppins',
        fontSize: height,
        fontWeight: FontWeight.w900,
      ),
      children: [
        for (var i = 0; i < parts.length; i++)
          TextSpan(
            text: '${i == 0 ? '' : '   '}${parts[i].$1}',
            style: TextStyle(color: parts[i].$2.withValues(alpha: opacity)),
          ),
      ],
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout(maxWidth: size.width - 12);
  final origin = Offset(
    (centre.dx - painter.width / 2).clamp(6.0, size.width - painter.width - 6),
    (centre.dy - painter.height / 2).clamp(
      4.0,
      math.max(4.0, size.height - painter.height - 4),
    ),
  );
  final bounds = (origin & painter.size).inflate(3.5);
  final rowHeight = bounds.height + 3;
  try {
    for (final row in const [0, -1, -2, 1, 2]) {
      final shift = Offset(0, row * rowHeight);
      final slot = bounds.shift(shift);
      if (slot.top < 0 ||
          slot.bottom > size.height ||
          occupiedLabels.any((other) => other.inflate(2).overlaps(slot))) {
        continue;
      }
      occupiedLabels.add(slot);
      canvas.drawRRect(
        RRect.fromRectAndRadius(slot, const Radius.circular(4)),
        Paint()..color = _ink.withValues(alpha: .86 * opacity),
      );
      painter.paint(canvas, origin + shift);
      return true;
    }
    return false;
  } finally {
    painter.dispose();
  }
}

void _paintVeyrth(
  Canvas canvas,
  ui.Image? atlas,
  LiteEnemy enemy,
  bool vulnerable,
  double time,
  double animationLead,
) {
  final minion = enemy.kind == LiteEnemyKind.minionVeyrth;
  final solid = minion || vulnerable;
  const violet = Color(0xffad7cc4);
  if (enemy.hp <= 0) {
    canvas.rotate(1.18);
    canvas.scale(.70);
  } else if (!solid) {
    _oval(
      canvas,
      Offset.zero,
      1.92,
      .54,
      const Color(0x226e4589),
      stroke: violet.withValues(alpha: .78),
      strokeWidth: .061,
    );
    _dryBrush(
      canvas,
      const Offset(-.72, -.46),
      const Offset(.032, -.104),
      const Offset(.213, -.15),
      violet.withValues(alpha: .53),
      11,
      width: .036,
    );
  }
  final height = minion ? 1.07 : 2.33;
  final width = minion ? 1.85 : 2.62;
  final hover = math.sin(time * 4.4 + enemy.id) * (minion ? .11 : .08);
  if (atlas != null) {
    final cell = atlas.width / 2;
    final scale = cell / 448;
    final left = minion ? cell : 0.0;
    final src = Rect.fromLTWH(
      left + 8 * scale,
      (minion ? 244 : 136) * scale,
      432 * scale,
      (minion ? 196 : 304) * scale,
    );
    final draw = Paint()..filterQuality = FilterQuality.medium;
    if (!solid) {
      draw.colorFilter = const ColorFilter.matrix([
        .82,
        0,
        0,
        0,
        14,
        0,
        .60,
        0,
        0,
        0,
        0,
        0,
        .96,
        0,
        18,
        0,
        0,
        0,
        .34,
        0,
      ]);
    }
    final rig = minion ? _inkVeyrthEcho : _inkVeyrth;
    _inkActorSprite(
      canvas,
      atlas,
      src,
      Rect.fromLTWH(-width * .50, -height + hover, width, height),
      draw,
      rig,
      grounded: false,
      phase:
          time * 5.1 +
          _stridePhase(enemy.stride, rig.strideMetres, animationLead),
      strength: minion ? .70 : .56,
      anticipation: enemy.attacking ? .7 : 0,
      strike: enemy.strikePose / .24,
    );
    return;
  }
  _eliteSpecter(canvas, enemy.kind, hover, solid: solid);
}

void _eliteSpecter(
  Canvas canvas,
  LiteEnemyKind kind,
  double hover, {
  bool solid = true,
}) {
  final form = kind == LiteEnemyKind.veyrth ? 1.31 : .88;
  final color = kind == LiteEnemyKind.luce
      ? const Color(0xffc7ac7a)
      : kind == LiteEnemyKind.minionVeyrth
      ? const Color(0xffad7cc4)
      : const Color(0xff6e495f);
  canvas.save();
  canvas.translate(0, hover);
  canvas.scale(form);
  final fabric = Path()
    ..moveTo(-.78, -.13)
    ..lineTo(-.59, -.88)
    ..quadraticBezierTo(-.54, -1.47, -.34, -1.43)
    ..lineTo(-.15, -1.82)
    ..lineTo(.24, -1.74)
    ..lineTo(.40, -1.39)
    ..quadraticBezierTo(.91, -1.22, .76, -.84)
    ..lineTo(.89, -.26)
    ..lineTo(.53, -.34)
    ..lineTo(.40, -.11)
    ..lineTo(.23, -.30)
    ..lineTo(-.13, -.13)
    ..lineTo(-.34, -.27)
    ..lineTo(-.78, -.13)
    ..close();
  _brushShape(
    canvas,
    fabric,
    color.withValues(alpha: solid ? 1 : .48),
    _actorInk,
    .075,
  );
  _poly(canvas, const [
    Offset(-.22, -1.54),
    Offset(.13, -1.57),
    Offset(.34, -1.35),
    Offset(.11, -1.15),
    Offset(-.21, -1.12),
    Offset(-.38, -1.31),
  ], _actorInk);
  _poly(canvas, const [
    Offset(-.21, -1.36),
    Offset(.16, -1.39),
    Offset(.07, -1.24),
    Offset(-.12, -1.26),
  ], const Color(0xffdc9ac4));
  _dryBrush(
    canvas,
    const Offset(.21, -.57),
    const Offset(.06, -.081),
    const Offset(.029, .40),
    _actorInk.withValues(alpha: .73),
    7,
    width: .043,
  );
  canvas.restore();
}

void _beamWarning(Canvas canvas, Offset source, Offset target, double windup) {
  final delta = target - source;
  if (delta.distanceSquared < .01) return;
  final extent = delta.distance;
  final direction = delta / extent;
  final guide = Path();
  for (var position = 0.35; position < extent; position += .95) {
    final a = source + direction * position;
    final b = source + direction * math.min(extent, position + .48);
    guide
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy);
  }
  final charge = (1 - windup / .75).clamp(0.0, 1.0);
  const alarm = Color(0xffe9a1a7);
  canvas.drawPath(
    guide,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .07 + charge * .072
      ..color = alarm.withValues(alpha: .55 + charge * .41),
  );
  _oval(
    canvas,
    source,
    1.45,
    1.45,
    alarm.withValues(alpha: .15),
    stroke: alarm.withValues(alpha: .86),
    strokeWidth: .055,
  );
}

void _paintBeamFloor(Canvas canvas, LiteBeam beam) {
  final a = _offset(beam.origin);
  final b = _offset(beam.end);
  const outline = Color(0xffa04477);
  _lines(canvas, [a, b], outline.withValues(alpha: .62), .64);
  _lines(canvas, [a, b], const Color(0xfffab2a0), .26);
  _lines(canvas, [a, b], const Color(0xfffae3bf), .084);
}

void _paintBeamContact(Canvas canvas, LiteBeam beam) {
  final point = _offset(beam.end);
  if (beam.coverContact <= 0) return;
  final crack = (beam.coverContact / LiteRun.finalBeamCoverSeconds).clamp(
    0.0,
    1.0,
  );
  final spread = .32 + crack * .65;
  _oval(
    canvas,
    point,
    spread,
    spread * .80,
    const Color(0xaad87863),
    stroke: const Color(0xfff6c79e),
    strokeWidth: .055,
  );
  _dryBrush(
    canvas,
    point - const Offset(.16, .15),
    const Offset(.049, .078),
    Offset(spread, .29),
    const Color(0xffe3a079),
    6,
    width: .043,
  );
}

final _monsterSampler = Paint()..filterQuality = FilterQuality.low;

bool _paintMonster(
  Canvas canvas,
  ui.Image atlas,
  LiteEnemyKind kind,
  int id,
  LiteStride stride,
  double time,
  double animationLead, {
  bool fallen = false,
  double? windup,
  double hitFlash = 0,
  double strike = 0,
  bool clashing = false,
  bool hideRifleBarrel = false,
  ui.Image? banditGaits,
}) {
  if (kind == LiteEnemyKind.scostubandito &&
      banditGaits != null &&
      !fallen &&
      windup == null &&
      hitFlash <= 0 &&
      strike <= 0 &&
      !clashing &&
      !hideRifleBarrel &&
      stride.strength >= .15) {
    const posesPerGait = 6;
    const groundInCell = 296 / 320;
    final running = !(stride.walking ?? (stride.speed < 3.0));
    final distance = stride.distance + stride.speed * animationLead;
    final cycleLength = running ? 2.68 : 1.52;
    final frame =
        (distance * posesPerGait / cycleLength).floor() % posesPerGait;
    final cell = banditGaits.width / posesPerGait;
    final art = Rect.fromLTWH(frame * cell, running ? cell : 0, cell, cell);
    final height = _enemyHeight(kind);
    final extent = height * 1.42;
    canvas.drawImageRect(
      banditGaits,
      art,
      Rect.fromLTWH(-height * .70, -extent * groundInCell, extent, extent),
      _monsterSampler,
    );
    return true;
  }
  final cell = atlas.width / 3;
  final rows = (atlas.height / cell).round();
  final index = rows == 1
      ? kind.index - LiteEnemyKind.ragnoSaldatore.index
      : kind.index;
  if (index < 0 || index >= rows * 3) return false;

  final original = Rect.fromLTWH(
    index % 3 * cell,
    index ~/ 3 * cell,
    cell,
    cell,
  );
  final height = _enemyHeight(kind) + .38;
  final sway = math.sin(time * 6 + id) * .029;
  final flyer = kind == LiteEnemyKind.dronePostea;
  final hover = flyer ? .20 + math.sin(time * 7 + id) * .083 : 0.0;
  canvas.save();
  if (fallen) {
    canvas.rotate(1.16);
    canvas.scale(.72);
  } else if (windup != null) {
    final tension = (1 - windup / .46).clamp(0.0, 1.0);
    canvas.rotate(
      kind == LiteEnemyKind.granScostumato
          ? -.045 - .075 * tension
          : .03 + .07 * tension,
    );
    canvas.scale(1 + .04 * tension, 1 - .045 * tension);
  } else if (hitFlash > 0) {
    final stagger = (hitFlash / .17).clamp(0.0, 1.0);
    canvas.translate(-.11 * stagger, 0);
    canvas.rotate(-.065 * stagger);
  }
  final pose = Rect.fromLTWH(
    -height * .55,
    -height + sway - hover,
    height * 1.10,
    height,
  );
  if (hideRifleBarrel) {
    canvas.clipPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(pose.inflate(.45))
        ..addRect(
          Rect.fromLTRB(
            pose.left + pose.width * .74,
            pose.top + pose.height * .43,
            pose.right + .20,
            pose.top + pose.height * .67,
          ),
        ),
    );
  }
  final rig = _inkEnemyRigs[kind];
  if (rig == null || fallen) {
    canvas.drawImageRect(atlas, original, pose, _monsterSampler);
  } else {
    final strength = clashing ? 0.0 : stride.strength;
    final running = !flyer && stride.speed >= 3.5;
    final pace = running ? 1.22 : .84;
    final phase = _stridePhase(stride, rig.strideMetres * pace, animationLead);
    if (running) {
      canvas.translate(
        .055 * strength,
        -.14 * math.pow(math.sin(phase), 2).toDouble() * strength,
      );
      canvas.rotate(-.035 * strength);
    }
    final strain = windup != null
        ? (.24 + (1 - windup / .46).clamp(0.0, 1.0) * .76)
        : 0.0;
    final isSpider = kind == LiteEnemyKind.ragnoSaldatore;
    final hit = ((strike - animationLead) / .24).clamp(0.0, 1.0);
    final attackMotion = switch (kind) {
      LiteEnemyKind.ragnoSaldatore => _spiderTailMotion(windup, hit * .24),
      LiteEnemyKind.miruscyrus => _mantisClawMotion(windup, hit),
      LiteEnemyKind.costrutto => _constructArmMotion(windup, hit),
      _ => null,
    };
    final compress = switch (kind) {
      LiteEnemyKind.ragnoSaldatore => strain * .038,
      LiteEnemyKind.slime => .055 + math.sin(time * 6 + phase) * .048,
      LiteEnemyKind.babyForestDemon || LiteEnemyKind.forestDemon =>
        (.02 + .034 * math.cos(phase * 2)) * strength,
      _ => 0.0,
    };
    _inkActorSprite(
      canvas,
      atlas,
      original,
      pose,
      _monsterSampler,
      rig,
      phase: flyer ? time * 12 : phase,
      strength: flyer ? .40 : strength,
      anticipation: isSpider ? strain * .22 : strain,
      strike: isSpider ? hit * .24 : hit,
      compress: compress + (flyer ? 0 : _stepCompression(phase) * strength),
      grounded: !flyer && kind != LiteEnemyKind.slime,
      running: running,
      handMotion: attackMotion,
      secondaryMotion: kind == LiteEnemyKind.miruscyrus
          ? _mantisWingMotion(time, strength, strain, hit)
          : null,
    );
    if (isSpider && attackMotion != null) {
      _paintSpiderCharge(canvas, pose, attackMotion, windup != null, time);
    }
    if (kind == LiteEnemyKind.miruscyrus && hit > 0) {
      _paintMantisEdge(canvas, pose, hit);
    }
    if (flyer && (strain > 0 || hit > 0)) {
      _paintDroneThrottle(canvas, pose, strain, hit, time);
    }
    if (flyer) _paintDroneRotor(canvas, pose, time);
  }
  canvas.restore();
  return true;
}

bool _hasDefaultAppearance(OculumLiteAppearance look, LiteHero hero) =>
    look.sameAs(oculumLiteDefaultAppearance(hero), includeInkFinish: false);

int? _hostMotionFrame(LiteRun run, double animationLead) {
  if (run.hero.specialTalent ||
      run.hero == LiteHero.duplicatore ||
      run.hero == LiteHero.ashley || run.dead ||
      run.hostDown || !run.isMoving || run.rescuing || run.intangible ||
      run.preparingAttack || run.attackCooldown > 0) return null;
  return _motionFrame(run.stride, animationLead);
}

int? _motionFrame(LiteStride stride, double animationLead) {
  if (stride.speed < 3.4) return null;
  final phase = _stridePhase(
    stride,
    _inkRunningFeet.strideMetres,
    animationLead,
  );
  return math.sin(phase) < 0 ? 2 : 1;
}

LiteBurstTrace? _activePhase(LiteBurstTrace? trace, double time) {
  if (trace == null || time >= trace.fadeStart) return null;
  return trace.kind == LiteBurstKind.phase || trace.kind == LiteBurstKind.open
      ? trace
      : null;
}

double _phaseFacing(LiteBurstTrace? phase, double facing) {
  final horizontal = phase?.direction.x ?? 0;
  return horizontal.abs() > .01 ? horizontal.sign : facing;
}

void _heroFrame(
  Canvas canvas,
  ui.Image strip,
  LiteWeapon weapon,
  LiteStride stride,
  int frame,
  Color trim,
  ui.Image? gear,
  double animationLead, {
  bool chakramAway = false,
}) {
  const height = 2.28;
  const width = height * _isometricY;
  final size = strip.width / 2;
  final origin = Offset(size * (frame % 2), size * (frame ~/ 2));
  final contact = frame == 3 ? .59 : .54;
  final pose = Rect.fromLTWH(-width * contact, -height * .971, width, height);
  Offset anchor(Offset pixel) =>
      pose.topLeft +
      Offset(pixel.dx / 336 * pose.width, pixel.dy / 336 * pose.height);
  final wearsHandEquipment = _wearsHandEquipment(weapon);
  canvas.save();
  if (frame != 3) {
    _groundedMotion(
      canvas,
      stride,
      animationLead,
      strideMetres: _inkRunningFeet.strideMetres,
    );
    if (weapon == LiteWeapon.doppieLame) {
      // The running cels have closed fists at different points in each step.
      // Paint the hilts under the gloves, trailing blade first.
      if (gear != null) {
        final (rearFist, frontFist) = frame == 1
            ? (const Offset(98, 154), const Offset(267, 124))
            : (const Offset(100, 147), const Offset(284, 108));
        _drawInkPart(
          canvas,
          gear,
          _inkOffDagger,
          at: anchor(rearFist),
          angle: -2.65,
        );
        _drawInkPart(
          canvas,
          gear,
          _inkWeapons[LiteWeapon.doppieLame]!,
          at: anchor(frontFist),
          angle: -.38,
        );
      }
    } else if (!wearsHandEquipment &&
        !(weapon.moveset == LiteWeapon.chakram && chakramAway)) {
      // Other equipment is stowed behind the leading shoulder until attack.
      _actor(canvas, const Offset(-.13, -1.18), .74, .74, () {
        canvas.rotate(-2.23);
        _holdWeapon(canvas, weapon, gear, trim, _actorInk);
      });
    }
  }
  canvas.drawImageRect(
    strip,
    origin & Size.square(size),
    pose,
    Paint()..filterQuality = FilterQuality.medium,
  );
  if (wearsHandEquipment) {
    // Wrist and elbow anchors from the 336 px running and phase cels.
    final (farWrist, farElbow, nearWrist, nearElbow) = switch (frame) {
      1 => (
        const Offset(102, 144), const Offset(113, 122),
        const Offset(256, 135), const Offset(242, 147),
      ),
      2 => (
        const Offset(106, 139), const Offset(121, 119),
        const Offset(267, 121), const Offset(253, 136),
      ),
      _ => (
        const Offset(101, 154), const Offset(144, 141),
        const Offset(200, 302), const Offset(207, 265),
      ),
    };
    _paintWornGauntlet(
      canvas,
      gear,
      anchor(farWrist),
      anchor(farElbow),
      trim,
      _actorInk,
      weapon: weapon,
      offHand: true,
    );
    _paintWornGauntlet(
      canvas,
      gear,
      anchor(nearWrist),
      anchor(nearElbow),
      trim,
      _actorInk,
      weapon: weapon,
    );
  }
  canvas.restore();
}

// Alpha trim per illustrated cell, measured on the original square atlas.
// The destination is grounded on the collision box's farthest front edge.
const _coverTrims = [
  Rect.fromLTRB(34, 90, 594, 576),
  Rect.fromLTRB(24, 72, 592, 586),
  Rect.fromLTRB(33, 111, 592, 550),
  Rect.fromLTRB(6, 102, 602, 553),
];

void _queueExplorationWall(
  Canvas canvas,
  List<(double, VoidCallback)> jobs,
  ui.Image atlas,
  Rect wall,
  LiteBiome biome,
) {
  final horizontal = wall.width > wall.height;
  final length = wall.longestSide;
  final count = (length / (horizontal ? 1.04 : .81)).ceil();
  final span = length / count;
  for (var index = 0; index < count; index++) {
    final along = (index + .5) * span;
    final center = horizontal
        ? Offset(wall.left + along, wall.center.dy)
        : Offset(wall.center.dx, wall.top + along);
    final stone = Rect.fromCenter(
      center: center,
      width: horizontal ? span * 1.14 : .81,
      height: horizontal ? .56 : span * .98,
    );
    _shadow(
      canvas,
      center + const Offset(.14, .13),
      stone.width * .67,
      stone.height * .62,
      alpha: .45,
    );
    jobs.add((
      stone.bottom,
      () => _illustratedCover(canvas, atlas, stone, biome),
    ));
  }
}

void _illustratedCover(
  Canvas canvas,
  ui.Image atlas,
  Rect bounds,
  LiteBiome biome,
) {
  final cell = _terrainCell(biome);
  final trim = _coverTrims[cell];
  final scale = atlas.width / 1254;
  final x = (cell % 2) * 627;
  final y = (cell ~/ 2) * 627;
  final source = Rect.fromLTRB(
    (x + trim.left) * scale,
    (y + trim.top) * scale,
    (x + trim.right) * scale,
    (y + trim.bottom) * scale,
  );
  final width = bounds.width + .12;
  final height = width * source.height / (source.width * _isometricY);
  final rows = (bounds.height / (width * 1.24)).ceil().clamp(1, 5);
  final stride = bounds.height / rows;
  final paint = Paint()..filterQuality = FilterQuality.medium;
  if (biome == LiteBiome.deserto) paint.colorFilter = _desertMineralInk;
  for (var row = 0; row < rows; row++) {
    final bottom = bounds.top + stride * (row + 1) + .07;
    canvas.drawImageRect(
      atlas,
      source,
      Rect.fromLTWH(
        bounds.center.dx - width / 2,
        bottom - height,
        width,
        height,
      ),
      paint,
    );
  }
}

void _obstacle(Canvas canvas, Rect r, LiteBiome biome, _Palette tone) {
  final height = r.width > 2.1 ? .65 : .92;
  final top = r.top - height;
  final bottom = r.bottom - height;
  final right = r.right;
  final left = r.left;
  _poly(
    canvas,
    [
      Offset(left, bottom),
      Offset(right, bottom),
      Offset(right, r.bottom),
      Offset(left + .08, r.bottom),
    ],
    tone.rubble,
    stroke: _ink,
  );
  _poly(
    canvas,
    [
      Offset(left, top + .14),
      Offset(left + r.width * .11, top),
      Offset(right - .12, top + .10),
      Offset(right, bottom - .10),
      Offset(right - r.width * .24, bottom + .10),
      Offset(left + .06, bottom - .04),
    ],
    tone.edge,
    stroke: _ink,
  );
  _poly(canvas, [
    Offset(left + .20, top + .24),
    Offset(right - .24, top + .18),
    Offset(left + r.width * .38, top + .37),
    Offset(left + .20, bottom - .10),
  ], tone.light.withValues(alpha: .51));
  final n = math.max(2, (r.width / .48).round());
  for (var i = 1; i < n; i++) {
    final x = left + r.width * i / n;
    _lines(
      canvas,
      [
        Offset(x - .1, top + .11),
        Offset(x + .05, bottom - .08),
        Offset(x, r.bottom - .03),
      ],
      _ink.withValues(alpha: .65),
      .034,
    );
  }
  if (biome == LiteBiome.campo) {
    _campObstacleDetail(canvas, r, bottom, tone);
  } else if (biome == LiteBiome.foresta) {
    _forestObstacleDetail(canvas, r, bottom, tone);
  } else if (biome == LiteBiome.postea) {
    _poly(
      canvas,
      [
        Offset(left + .10, bottom - .07),
        Offset(right - .07, bottom - .05),
        Offset(right - .21, r.bottom - .14),
        Offset(left + .23, r.bottom - .17),
      ],
      const Color(0xff24242f),
      stroke: _ink,
      width: .066,
    );
    _lines(
      canvas,
      [
        Offset(left + .19, bottom + .20),
        Offset(r.center.dx - .18, bottom + .20),
        Offset(r.center.dx + .04, r.bottom - .27),
        Offset(right - .18, r.bottom - .25),
      ],
      tone.light.withValues(alpha: .83),
      .062,
    );
    _dryBrush(
      canvas,
      Offset(left + .25, bottom - .34),
      Offset(r.width * .113, .034),
      const Offset(.143, -.20),
      tone.light.withValues(alpha: .64),
      7,
      width: .031,
    );
  } else {
    for (var x = left + .27; x < right - .11; x += .68) {
      canvas.drawLine(
        Offset(x, bottom + .25),
        Offset(math.min(x + .41, right - .09), bottom + .25),
        Paint()
          ..strokeWidth = .033
          ..color = tone.light.withValues(alpha: .54),
      );
    }
  }
  _dryBrush(
    canvas,
    Offset(left + .20, r.bottom - .14),
    Offset(r.width * .092, -.018),
    Offset(.06, -height * .39),
    _ink.withValues(alpha: .55),
    7,
    width: .046,
  );
}

void _campObstacleDetail(Canvas canvas, Rect r, double bottom, _Palette tone) {
  final long = r.width >= 2.5 || r.height >= 2.5;
  final plankY = r.bottom - .30;
  _lines(
    canvas,
    [Offset(r.left + .11, plankY + .04), Offset(r.right - .08, plankY)],
    _ink,
    .25,
  );
  _lines(
    canvas,
    [Offset(r.left + .11, plankY), Offset(r.right - .08, plankY - .04)],
    tone.light.withValues(alpha: .78),
    .13,
  );
  for (var x = r.left + .37; x < r.right - .09; x += long ? .52 : .88) {
    _poly(
      canvas,
      [
        Offset(x - .21, r.bottom - .09),
        Offset(x - .24, bottom - .36),
        Offset(x - .10, bottom - .63),
        Offset(x + .10, bottom - .43),
        Offset(x + .15, r.bottom - .08),
      ],
      tone.edge,
      stroke: _ink,
      width: .047,
    );
  }
}

void _forestObstacleDetail(
  Canvas canvas,
  Rect r,
  double bottom,
  _Palette tone,
) {
  final center = Offset(r.center.dx, bottom - .25);
  for (var i = -2; i <= 2; i++) {
    _poly(
      canvas,
      [
        center + Offset(i * r.width / 6, -.15),
        center + Offset(i * r.width / 5, -.45 - i.abs() * .09),
        center + Offset(i * r.width / 5 + .35, -.65),
        center + Offset(i * r.width / 6 + .45, .23 - i.abs() * .08),
      ],
      tone.light.withValues(alpha: .65),
      stroke: _ink,
      width: .045,
    );
  }
  _lines(
    canvas,
    [
      center,
      center + const Offset(.33, .40),
      center + Offset(r.width * .32, r.height * .46),
    ],
    tone.rubble,
    .14,
  );
}

final _emberLivery = Paint()
  ..colorFilter = const ColorFilter.matrix([
    1.14,
    .16,
    .05,
    0,
    0,
    .02,
    .73,
    .10,
    0,
    0,
    .06,
    .08,
    .57,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ]);
final _eclipseLivery = Paint()
  ..colorFilter = const ColorFilter.matrix([
    .75,
    .09,
    .12,
    0,
    0,
    .02,
    .83,
    .21,
    0,
    0,
    .14,
    .17,
    1.10,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ]);
final _patinaLivery = Paint()
  ..colorFilter = const ColorFilter.matrix([
    .74,
    .13,
    .03,
    0,
    0,
    .10,
    .92,
    .14,
    0,
    0,
    .10,
    .20,
    .89,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ]);

Paint? _heroLivery(LiteHero hero, LiteInkFinish finish) {
  if (hero == LiteHero.polloMeccanico) return null;
  return switch (finish) {
    LiteInkFinish.canonica || LiteInkFinish.tattica => null,
    LiteInkFinish.cremisi => _emberLivery,
    LiteInkFinish.patina => _patinaLivery,
  };
}

void _actor(
  Canvas canvas,
  Offset at,
  double sx,
  double sy,
  VoidCallback draw, {
  Paint? pigment,
  bool phasePose = false,
}) {
  canvas.save();
  canvas.translate(at.dx, at.dy);
  canvas.scale(sx, sy);
  final appearancePaint = phasePose
      ? (pigment == null ? Paint() : Paint.from(pigment))
      : pigment;
  if (appearancePaint != null) {
    if (phasePose) {
      // Body and equipment share the opacity. The global trace draws the wake.
      final tint = appearancePaint.color;
      appearancePaint.color = tint.withValues(alpha: tint.a * .90);
    }
    final bounds = phasePose && pigment == null
        ? const Rect.fromLTRB(-3.8, -4.1, 3.8, 1.35)
        : const Rect.fromLTRB(-6, -8, 6, 3.3);
    canvas.saveLayer(bounds, appearancePaint);
  }
  draw();
  if (appearancePaint != null) canvas.restore();
  canvas.restore();
}

void _shadow(
  Canvas canvas,
  Offset at,
  double rx,
  double ry, {
  double alpha = .57,
}) {
  canvas.drawOval(
    Rect.fromCenter(center: at, width: rx * 2, height: ry * 2),
    Paint()..color = _ink.withValues(alpha: alpha),
  );
}

void _poly(
  Canvas canvas,
  List<Offset> points,
  Color color, {
  Color? stroke,
  double width = .055,
}) {
  final path = Path()..addPolygon(points, true);
  canvas.drawPath(path, Paint()..color = color);
  if (stroke != null) {
    canvas.drawPath(
      path,
      Paint()
        ..color = stroke
        ..strokeWidth = width
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
  }
}

void _lines(Canvas canvas, List<Offset> points, Color color, double width) {
  final path = Path()..addPolygon(points, false);
  canvas.drawPath(
    path,
    Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke,
  );
}

void _dryBrush(
  Canvas canvas,
  Offset first,
  Offset step,
  Offset direction,
  Color color,
  int count, {
  double width = .023,
}) {
  final scratches = Path();
  for (var index = 0; index < count; index++) {
    final at = first + step * index.toDouble();
    final taper = 1 - (index % 4) * .16;
    final end = at + direction * taper;
    final middle = Offset.lerp(at, end, .39)! + const Offset(.005, -.018);
    scratches
      ..moveTo(at.dx, at.dy)
      ..lineTo(middle.dx - width * .58, middle.dy + width * .5)
      ..lineTo(end.dx, end.dy)
      ..lineTo(middle.dx + width * .68, middle.dy - width * .53)
      ..close();
  }
  canvas.drawPath(scratches, Paint()..color = color);
}

void _oval(
  Canvas canvas,
  Offset center,
  double width,
  double height,
  Color color, {
  Color? stroke,
  double strokeWidth = .05,
}) {
  final rect = Rect.fromCenter(center: center, width: width, height: height);
  canvas.drawOval(rect, Paint()..color = color);
  if (stroke != null) {
    canvas.drawOval(
      rect,
      Paint()
        ..color = stroke
        ..strokeWidth = strokeWidth
        ..style = PaintingStyle.stroke,
    );
  }
}

const _actorInk = Color(0xff171015);
const _bootLeather = Color(0xff795043);
const _rimLeather = Color(0xffaa7658);

class _InkPart {
  _InkPart(this.pivot, this.size, this.rotation, [List<Offset>? cut])
    : mask = cut == null ? null : (Path()..addPolygon(cut, true));
  final Offset pivot;
  final double size;
  final double rotation;
  final Path? mask;
}

const _leftGauntletCut = [
  Offset(0, 18),
  Offset(116, 18),
  Offset(101, 94),
  Offset(87, 132),
  Offset(84, 191),
  Offset(0, 191),
];

final _inkWeapons = <LiteWeapon, _InkPart>{
  LiteWeapon.boomerang: _InkPart(const Offset(51, 142), .010, .68),
  LiteWeapon.spadaScudo: _InkPart(const Offset(38, 145), .010, 1.14, const [
    Offset(0, 0),
    Offset(100, 0),
    Offset(93, 73),
    Offset(73, 115),
    Offset(70, 192),
    Offset(0, 192),
  ]),
  LiteWeapon.guanti: _InkPart(
    const Offset(71, 83),
    .0065,
    -1.89,
    _leftGauntletCut,
  ),
  LiteWeapon.arco: _InkPart(const Offset(75, 102), .007, 2.34, const [
    Offset(0, 0),
    Offset(192, 0),
    Offset(192, 46),
    Offset(158, 56),
    Offset(131, 65),
    Offset(108, 95),
    Offset(72, 133),
    Offset(52, 178),
    Offset(0, 192),
  ]),
  LiteWeapon.scettro: _InkPart(const Offset(76, 119), .010, .96),
  LiteWeapon.falceRunica: _InkPart(const Offset(57, 120), .0103, .81),
  LiteWeapon.doppieLame: _InkPart(const Offset(62, 132), .0083, .98, const [
    Offset(0, 0),
    Offset(135, 0),
    Offset(122, 79),
    Offset(104, 85),
    Offset(88, 100),
    Offset(76, 122),
    Offset(64, 185),
    Offset(0, 191),
  ]),
  LiteWeapon.carabinaImpulsi: _InkPart(const Offset(60, 154), .0102, .37),
  LiteWeapon.balestraRunica: _InkPart(const Offset(48, 132), .011, .80),
  LiteWeapon.fucileScostubandito: _InkPart(const Offset(60, 114), .0115, .61),
  LiteWeapon.pistolaRicognitore: _InkPart(const Offset(48, 105), .0063, .40),
  LiteWeapon.piccaOssidiana: _InkPart(const Offset(80, 111), .0145, .85),
  LiteWeapon.piccaVaitern: _InkPart(const Offset(72, 111), .014, .87),
  LiteWeapon.vergaCorvina: _InkPart(const Offset(68, 107), .011, .89),
  LiteWeapon.martelloForgia: _InkPart(const Offset(56, 134), .0128, 1.03),
  LiteWeapon.spadoneBrigante: _InkPart(const Offset(45, 154), .0124, .82),
  LiteWeapon.beccoCaverna: _InkPart(const Offset(45, 146), .014, .74),
  LiteWeapon.falceFunerys: _InkPart(const Offset(44, 142), .014, .89),
  LiteWeapon.bobinaPostea: _InkPart(const Offset(46, 137), .0106, .78),
};
final _relicWeaponGrips = {
  LiteRelicFamily.orbita: _InkPart(const Offset(101, 113), .0084, -.94),
  LiteRelicFamily.terramaul: _InkPart(const Offset(96, 130), .0125, math.pi / 2),
  LiteRelicFamily.segugio: _InkPart(const Offset(61, 143), .0052, -.22),
  LiteRelicFamily.canna: _InkPart(const Offset(85, 121), .016, 1.24),
  LiteRelicFamily.spadaLusier: _InkPart(const Offset(95, 31), .0102, -math.pi / 2),
  LiteRelicFamily.mazzaGuardiano: _InkPart(
    const Offset(95, 133), .0115, math.pi / 2,
  ),
};

_InkPart? _weaponGripPart(LiteWeapon weapon) =>
    _inkWeapons[weapon] ?? _relicWeaponGrips[weapon.relicFamily];

bool _wearsHandEquipment(LiteWeapon weapon) =>
    weapon == LiteWeapon.guanti || weapon == LiteWeapon.cheleRasvyr;

final _inkShield = _InkPart(const Offset(121, 125), .0084, 0, const [
  Offset(94, 73),
  Offset(180, 73),
  Offset(181, 187),
  Offset(69, 187),
  Offset(73, 115),
]);
const _rightGauntletCut = [
  Offset(116, 18),
  Offset(191, 18),
  Offset(191, 191),
  Offset(84, 191),
  Offset(87, 132),
  Offset(101, 94),
];
// The wrist sits below the leather cuff. Rotate the finger axis in line with
// the forearm so the cuff follows the sleeve in idle, running and punches.
final _inkWornGlove = _InkPart(
  const Offset(59, 108),
  .0047,
  -1.95,
  _leftGauntletCut,
);
final _inkWornOffGlove = _InkPart(
  const Offset(132, 115),
  .0047,
  -1.88,
  _rightGauntletCut,
);
final _inkWornClaw = _InkPart(
  const Offset(53, 65), .0051, -2.05, _leftGauntletCut,
);
final _inkWornOffClaw = _InkPart(
  const Offset(134, 83), .0051, -2.03, _rightGauntletCut,
);
final _inkOffDagger = _InkPart(const Offset(109, 144), .0083, .98, const [
  Offset(135, 0),
  Offset(192, 0),
  Offset(192, 192),
  Offset(64, 192),
  Offset(76, 122),
  Offset(88, 100),
  Offset(104, 85),
  Offset(122, 79),
]);
final _inkGearSampler = Paint()..filterQuality = FilterQuality.medium;

void _drawInkPart(
  Canvas canvas,
  ui.Image art,
  _InkPart part, {
  Offset at = Offset.zero,
  double angle = 0,
}) {
  canvas.save();
  canvas.translate(at.dx, at.dy);
  canvas.rotate(angle + part.rotation);
  canvas.scale(part.size);
  canvas.translate(-part.pivot.dx, -part.pivot.dy);
  final mask = part.mask;
  if (mask != null) canvas.clipPath(mask);
  canvas.drawImageRect(
    art,
    Rect.fromLTWH(0, 0, art.width.toDouble(), art.height.toDouble()),
    const Rect.fromLTWH(0, 0, 192, 192),
    _inkGearSampler,
  );
  canvas.restore();
}

// _drawInkPart uses a 192 px canvas. The grips of the 256 px sheet are
// (128, 200) and (128, 220), and the scale preserves .0072 m per source pixel.
final _stareyesPrimaryGrip = _InkPart(const Offset(96, 150), .0096, .88);
final _stareyesSecondaryGrip = _InkPart(const Offset(96, 165), .0096, .88);

bool _usesStareyesHandRig(
  LiteHero hero,
  LiteWeapon primary,
  LiteWeapon? fused,
) {
  if (hero != LiteHero.evasore && hero != LiteHero.duplicatore) return false;
  if (primary == LiteWeapon.stareyes) return true;
  return fused == LiteWeapon.stareyes &&
      switch (primary.moveset) {
        LiteWeapon.spadaScudo ||
        LiteWeapon.scettro ||
        LiteWeapon.boomerang ||
        LiteWeapon.chakram => true,
        _ => false,
      };
}

void _holdWeapon(
  Canvas canvas,
  LiteWeapon weapon,
  ui.Image? art,
  Color trim,
  Color ink,
) {
  // Stareyes is drawn only when the current pose supplies a verified grip.
  if (weapon == LiteWeapon.stareyes || weapon == LiteWeapon.armamentoNaturale) {
    return;
  }
  if (weapon == LiteWeapon.chakram) {
    _paintCanonicalChakram(canvas, art, tilt: .84, spin: -.12);
    return;
  }
  if (weapon == LiteWeapon.spadoneHires) {
    _paintHiresGreatsword(canvas);
    return;
  }
  final part = _weaponGripPart(weapon);
  if (art != null && part != null) {
    _drawInkPart(canvas, art, part);
    return;
  }
  final moveset = weapon.moveset;
  if (moveset == LiteWeapon.arco) canvas.translate(-.55, .032);
  if (weapon == LiteWeapon.pistolaRicognitore) {
    _paintWeaponItemFallback(canvas, weapon, trim);
    return;
  }
  _weapon(canvas, moveset, trim, ink);
}

void _paintWornGauntlet(
  Canvas canvas,
  ui.Image? art,
  Offset wrist,
  Offset elbow,
  Color trim,
  Color ink, {
  LiteWeapon weapon = LiteWeapon.guanti,
  bool offHand = false,
}) {
  final angle = (wrist - elbow).direction;
  if (art != null) {
    final part = weapon == LiteWeapon.cheleRasvyr
        ? (offHand ? _inkWornOffClaw : _inkWornClaw)
        : (offHand ? _inkWornOffGlove : _inkWornGlove);
    _drawInkPart(
      canvas,
      art,
      part,
      at: wrist,
      angle: angle,
    );
    return;
  }
  _actor(canvas, wrist, .74, .74, () {
    canvas.rotate(angle);
    _weapon(canvas, LiteWeapon.guanti, trim, ink);
  });
}

Offset _inkContact(_InkPart part, Offset pixel) {
  return _rotated((pixel - part.pivot) * part.size, part.rotation);
}

Offset _weaponSupport(LiteWeapon weapon, ui.Image? art) {
  // Support hand contacts are in the same 192 px coordinates as the grip.
  final contact = switch (weapon) {
    LiteWeapon.carabinaImpulsi => const Offset(125, 129),
    LiteWeapon.balestraRunica => const Offset(92, 82),
    LiteWeapon.fucileScostubandito => const Offset(105, 78),
    LiteWeapon.falceRunica => const Offset(42, 151),
    LiteWeapon.falceFunerys => const Offset(69, 108),
    LiteWeapon.piccaOssidiana || LiteWeapon.piccaVaitern =>
      const Offset(53, 141),
    LiteWeapon.beccoCaverna => const Offset(71, 114),
    LiteWeapon.spadoneBrigante => const Offset(31, 169),
    _ when weapon.relicFamily == LiteRelicFamily.canna => const Offset(72, 151),
    _ => null,
  };
  final part = _weaponGripPart(weapon);
  if (art != null && part != null && contact != null) {
    return _inkContact(part, contact);
  }
  return switch (weapon.moveset) {
    LiteWeapon.carabinaImpulsi || LiteWeapon.balestraRunica ||
    LiteWeapon.fucileScostubandito => const Offset(.68, .068),
    _ => const Offset(-.45, .30),
  };
}

void _paintBowDraw(Canvas canvas, Offset draw, {required bool showArrow}) {
  final part = _inkWeapons[LiteWeapon.arco]!;
  final a = _inkContact(part, const Offset(36, 169));
  final b = _inkContact(part, const Offset(156, 37));
  _lines(canvas, [a, draw, b], const Color(0xffe4c595), .019);
  if (!showArrow) return;
  _lines(
    canvas,
    [draw, const Offset(.61, -.021)],
    const Color(0xffac7b56),
    .027,
  );
  _poly(
    canvas,
    const [Offset(.53, -.062), Offset(.69, -.017), Offset(.53, .025)],
    const Color(0xffd1c7ab),
    stroke: _actorInk,
    width: .016,
  );
}

final _evasorBody = Path()
  ..fillType = PathFillType.evenOdd
  ..addRect(const Rect.fromLTWH(0, 0, 336, 336))
  ..addPolygon(const [
    Offset(98, 139),
    Offset(121, 133),
    Offset(144, 147),
    Offset(145, 182),
    Offset(120, 205),
    Offset(95, 190),
  ], true)
  ..addPolygon(const [
    Offset(199, 129),
    Offset(217, 121),
    Offset(245, 140),
    Offset(261, 183),
    Offset(242, 206),
    Offset(206, 185),
  ], true);
final _duplicatorBody = Path()
  ..fillType = PathFillType.evenOdd
  ..addRect(const Rect.fromLTWH(0, 0, 336, 336))
  ..addPolygon(const [
    Offset(110, 133),
    Offset(144, 131),
    Offset(162, 150),
    Offset(174, 194),
    Offset(148, 213),
    Offset(121, 180),
  ], true)
  ..addPolygon(const [
    Offset(231, 125),
    Offset(264, 127),
    Offset(299, 155),
    Offset(313, 203),
    Offset(276, 221),
    Offset(243, 197),
  ], true);

void _armedFigure(Canvas canvas, ui.Image art, LiteHero hero, bool ghost) {
  const height = 2.28;
  const width = height * _isometricY;
  final cell = art.width / 2;
  canvas.save();
  canvas.translate(-width * .54, -height * .958);
  canvas.scale(width / 336, height / 336);
  canvas.clipPath(hero == LiteHero.evasore ? _evasorBody : _duplicatorBody);
  final paint = Paint()..filterQuality = FilterQuality.medium;
  if (ghost) {
    paint.colorFilter = const ColorFilter.mode(
      Color(0x768f6fc7),
      BlendMode.srcATop,
    );
  }
  canvas.drawImageRect(
    art,
    Rect.fromLTWH(0, 0, cell, cell),
    const Rect.fromLTWH(0, 0, 336, 336),
    paint,
  );
  canvas.restore();
}

void _brushShape(
  Canvas canvas,
  Path path,
  Color fill,
  Color ink,
  double width,
) {
  canvas.drawPath(path, Paint()..color = fill);
  canvas.drawPath(
    path,
    Paint()
      ..color = ink
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = width
      ..style = PaintingStyle.stroke,
  );
}

Offset _rotated(Offset offset, double angle) {
  final cosine = math.cos(angle);
  final sine = math.sin(angle);
  return Offset(
    offset.dx * cosine - offset.dy * sine,
    offset.dy * cosine + offset.dx * sine,
  );
}

bool _hasClonatoreWeaponCel(LiteWeapon weapon) => switch (weapon) {
  LiteWeapon.spadaScudo ||
  LiteWeapon.arco ||
  LiteWeapon.guanti ||
  LiteWeapon.scettro ||
  LiteWeapon.boomerang ||
  LiteWeapon.chakram ||
  LiteWeapon.falceRunica ||
  LiteWeapon.doppieLame ||
  LiteWeapon.carabinaImpulsi => true,
  _ => false,
};

void _paintClonatorePose(
  Canvas canvas,
  ui.Image atlas,
  ui.Image? heads,
  LiteWeapon weapon,
  OculumLiteAppearance appearance, {
  required bool spectral,
  LiteStride? stride,
  double animationLead = 0,
  double? attackElapsed,
  bool preparingAttack = false,
  ui.Image? chakramArt,
  bool chakramAway = false,
}) {
  final holdsChakram = weapon.moveset == LiteWeapon.chakram;
  final frame = switch (weapon.moveset) {
    LiteWeapon.spadaScudo => 0,
    LiteWeapon.arco => 1,
    LiteWeapon.guanti || LiteWeapon.chakram => 2,
    LiteWeapon.scettro => 3,
    LiteWeapon.boomerang => 4,
    LiteWeapon.falceRunica || LiteWeapon.piccaOssidiana => 5,
    LiteWeapon.doppieLame => 6,
    LiteWeapon.carabinaImpulsi ||
    LiteWeapon.balestraRunica ||
    LiteWeapon.fucileScostubandito => 7,
    _ => 2,
  };
  const cell = 384.0;
  final feminine = appearance.usesFeminineAtlas;
  final height = feminine
      ? 3.25
      : frame == 0 || frame == 4
      ? 3.84
      : 3.46;
  final (breadth, stature) = switch (appearance.body) {
    OculumLiteBody.masculine || OculumLiteBody.feminine => (1.0, 1.0),
    OculumLiteBody.androgynous => (.91, 1.04),
    OculumLiteBody.stocky => (1.16, .92),
    OculumLiteBody.longlimbed => (.86, 1.12),
  };
  final spriteHeight = height * stature;
  final width = height * _isometricY * breadth * (.87 + appearance.frame * .26);
  final source = Rect.fromLTWH(frame % 4 * cell, frame ~/ 4 * cell, cell, cell);
  final handMotion = _inkWeaponMotion(
    weapon,
    _inkGripRigs[feminine]![frame],
    attackElapsed,
    preparingAttack,
  );
  final running = (stride?.speed ?? 0) >= 3.5;
  final rig = _inkHeroFeet[feminine]![frame];
  final phase = _stridePhase(stride, rig.strideMetres, animationLead);
  final strength = (stride?.strength ?? 0.0) * (handMotion?.strideWeight ?? 1);
  final contact = (feminine ? 372 : 350) / cell;
  final heightWithWeight =
      spriteHeight * (1 - _stepCompression(phase) * strength);
  final destination = Rect.fromLTWH(
    -width * (183 / cell),
    -heightWithWeight * contact,
    width,
    heightWithWeight,
  );
  final ink = Paint()..filterQuality = FilterQuality.medium;
  if (spectral) {
    _oval(
      canvas,
      const Offset(0, .01),
      1.26,
      .32,
      const Color(0x357d5baa),
      stroke: const Color(0xff76588d),
    );
    ink.colorFilter = const ColorFilter.mode(
      Color(0xff9474ba),
      BlendMode.modulate,
    );
  }
  final customHead =
      heads != null && !_hasDefaultAppearance(appearance, LiteHero.duplicatore);
  if (!customHead && !weapon.isBossLoot && !holdsChakram) {
    _inkActorSprite(
      canvas,
      atlas,
      source,
      destination,
      ink,
      rig,
      phase: phase,
      strength: strength,
      clothFlow: strength,
      running: running,
      handMotion: handMotion,
    );
    return;
  }
  final necks = feminine
      ? const [
          Offset(198, 164),
          Offset(184, 110),
          Offset(238, 107),
          Offset(194, 132),
          Offset(212, 180),
          Offset(182, 174),
          Offset(234, 140),
          Offset(194, 145),
        ]
      : const [
          Offset(231, 205),
          Offset(186, 174),
          Offset(215, 180),
          Offset(184, 179),
          Offset(229, 198),
          Offset(178, 191),
          Offset(235, 180),
          Offset(168, 171),
        ];
  final neck = necks[frame];
  canvas.save();
  canvas.translate(destination.left, destination.top);
  canvas.scale(width / cell, heightWithWeight / cell);
  final originalHead = Path()
    ..addPolygon([
      neck + const Offset(-72, -42),
      neck + const Offset(-29, -67),
      neck + const Offset(31, -67),
      neck + const Offset(37, -21),
      neck + const Offset(19, -7),
      neck + const Offset(4, 0),
      neck + const Offset(-9, -6),
      neck + const Offset(-36, -8),
      neck + const Offset(-86, -12),
    ], true);
  if (feminine && frame == 4) {
    // This pose has a loose braid reaching past the regular hair silhouette.
    originalHead.addPolygon(const [
      Offset(73, 171),
      Offset(79, 153),
      Offset(101, 145),
      Offset(133, 143),
      Offset(151, 138),
      Offset(150, 160),
      Offset(132, 165),
      Offset(94, 171),
      Offset(84, 185),
      Offset(73, 184),
    ], true);
  }
  canvas.save();
  canvas.clipPath(
    Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(const Rect.fromLTWH(0, 0, cell, cell))
      ..addPath(customHead ? originalHead : Path(), Offset.zero)
      ..addPath(
        weapon.isBossLoot ? _oldWeaponSilhouette(weapon, feminine) : Path(),
        Offset.zero,
      ),
  );
  _inkActorSprite(
    canvas,
    atlas,
    source,
    const Rect.fromLTWH(0, 0, cell, cell),
    ink,
    rig,
    phase: phase,
    strength: strength,
    clothFlow: strength,
    running: running,
    handMotion: handMotion,
  );
  if (!spectral && appearance.cloth != const OculumLiteAppearance().cloth) {
    _paintCapeDye(
      canvas,
      atlas,
      source,
      neck,
      appearance.cloth,
      cell,
      rig: rig,
      phase: phase,
      strength: strength,
    );
  }
  canvas.restore();
  if (weapon.isBossLoot) {
    canvas.save();
    handMotion?.attach(canvas, cell);
    _paintBossWeaponAtGrip(canvas, weapon, feminine);
    canvas.restore();
  }
  if (holdsChakram && !chakramAway) {
    canvas.save();
    handMotion?.attach(canvas, cell);
    final hand = _inkGripRigs[feminine]![frame].pivot * cell;
    canvas.translate(hand.dx + 13, hand.dy - 5);
    canvas.scale(71);
    _paintCanonicalChakram(canvas, chakramArt, tilt: .80, spin: -.18);
    canvas.restore();
  }
  if (!customHead) {
    canvas.restore();
    return;
  }

  final defaults = const OculumLiteAppearance();
  if (appearance.outfit != defaults.outfit ||
      appearance.cloth != defaults.cloth ||
      appearance.accent != defaults.accent ||
      appearance.emblem != defaults.emblem) {
    _paintCostumeLayers(
      canvas,
      neck + const Offset(-14, 21),
      appearance,
      spectral: spectral,
      compact: frame == 0 || frame == 1 || frame == 7,
    );
  }

  final goblin = appearance.lineage == OculumLiteLineage.goblin;
  final family = goblin ? 1 : 0;
  const headCell = 280.0;
  final hairIndex = feminine
      ? switch (appearance.hairstyle) {
          OculumLiteHair.tied => 0,
          OculumLiteHair.shaggy => 1,
          _ => 2,
        }
      : appearance.hairstyle.needsPaintedSilhouette
      ? OculumLiteHair.cropped.index
      : appearance.hairstyle.index;
  final cut = Rect.fromLTWH(
    hairIndex * headCell,
    family * headCell,
    headCell,
    headCell,
  );
  final (faceWidth, faceHeight) = switch (appearance.face) {
    OculumLiteFace.angular => (1.0, 1.0),
    OculumLiteFace.rounded => (1.08, .92),
    OculumLiteFace.strong => (1.13, 1.03),
    OculumLiteFace.gaunt => (.88, 1.08),
    OculumLiteFace.square => (1.19, .91),
    OculumLiteFace.soft => (.95, .92),
  };
  final headWidth = (goblin ? 69 + appearance.ears * 12 : 68.0) * faceWidth;
  final headHeight = (feminine ? 63 : 61) * faceHeight;
  final head = Rect.fromLTWH(
    neck.dx - headWidth * .64,
    neck.dy - headHeight + 4,
    headWidth,
    headHeight,
  );
  final eyes = switch ((feminine, goblin)) {
    (true, false) => const [
      Offset(.74, .42),
      Offset(.73, .435),
      Offset(.64, .42),
    ],
    (true, true) => const [
      Offset(.74, .44),
      Offset(.68, .445),
      Offset(.66, .44),
    ],
    (false, false) => const [
      Offset(.69, .435),
      Offset(.72, .457),
      Offset(.64, .438),
    ],
    (false, true) => const [
      Offset(.76, .40),
      Offset(.70, .376),
      Offset(.67, .43),
    ],
  };
  _paintFaceLayers(
    canvas,
    heads,
    cut,
    head,
    appearance,
    iris: eyes[hairIndex],
    spectral: spectral,
  );
  canvas.restore();
}

final _ashleyWalkGrips = [
  _InkGripRig(const Offset(.417, .487), .075, .043, behind: true),
  _InkGripRig(const Offset(.402, .507), .075, .043, behind: true),
  _InkGripRig(const Offset(.428, .507), .075, .043, behind: true),
  _InkGripRig(const Offset(.488, .485), .075, .043, behind: true),
  _InkGripRig(const Offset(.502, .495), .075, .043, behind: true),
  _InkGripRig(const Offset(.501, .485), .075, .043, behind: true),
];
final _ashleyWalkRig = _InkRig([], strideMetres: 2.35);

void _paintAshleyWalk(
  Canvas canvas,
  ui.Image atlas,
  LiteStride stride,
  double animationLead,
  ui.Image? gear,
  LiteWeapon weapon,
  Offset aim, {
  required bool releasingChakram,
  required bool preparingAttack,
  double? attackElapsed,
}) {
  const columns = 3;
  const height = 2.48;
  final width =
      height * _isometricY * (atlas.width / columns) / (atlas.height / 2);
  final phase = _stridePhase(
    stride,
    _ashleyWalkRig.strideMetres,
    animationLead,
  );
  final frame =
      (phase * _ashleyWalkGrips.length / (2 * math.pi)).floor() %
      _ashleyWalkGrips.length;
  final cellWidth = atlas.width / columns;
  final cellHeight = atlas.height / 2;
  final source = Rect.fromLTWH(
    (frame % columns) * cellWidth,
    (frame ~/ columns) * cellHeight,
    cellWidth,
    cellHeight,
  );
  final pose = Rect.fromLTWH(-width / 2, -height, width, height);
  final grip = _ashleyWalkGrips[frame];
  final motion = _inkWeaponMotion(weapon, grip, attackElapsed, preparingAttack);
  _inkActorSprite(
    canvas,
    atlas,
    source,
    pose,
    Paint()..filterQuality = FilterQuality.medium,
    _ashleyWalkRig,
    phase: phase,
    strength: 0,
    handMotion: motion,
  );
  if (weapon != LiteWeapon.guanti && !releasingChakram) {
    _paintAshleyWeapon(canvas, gear, weapon, aim, pose, grip.pivot, motion);
  }
}

void _paintAshleyWeapon(
  Canvas canvas,
  ui.Image? gear,
  LiteWeapon weapon,
  Offset aim,
  Rect pose,
  Offset grip,
  _InkAttackMotion? motion,
) {
  final hand = grip + (motion?.travel ?? Offset.zero);
  canvas.save();
  canvas.translate(
    pose.left + hand.dx * pose.width,
    pose.top + hand.dy * pose.height,
  );
  canvas.rotate(aim.direction.clamp(-.34, .38) + (motion?.turn ?? 0));
  canvas.scale(.63);
  if (weapon == LiteWeapon.stareyes && gear != null) {
    _drawInkPart(canvas, gear, _stareyesPrimaryGrip);
  } else {
    _holdWeapon(canvas, weapon, gear, _sand, _ink);
  }
  canvas.restore();
}

void _paintAshley(
  Canvas canvas,
  ui.Image atlas,
  int frame,
  ui.Image? gear,
  LiteWeapon weapon,
  Offset aim, {
  LiteStride? stride,
  double animationLead = 0,
  double springRemaining = 0,
  double? attackElapsed,
  bool preparingAttack = false,
  bool releasingChakram = false,
}) {
  const left = [.086, .52, .039, .441];
  const top = [.015, .020, .56, .515];
  const right = [.393, .868, .372, .957];
  const bottom = [.492, .482, .986, .987];
  final source = Rect.fromLTRB(
    left[frame] * atlas.width,
    top[frame] * atlas.height,
    right[frame] * atlas.width,
    bottom[frame] * atlas.height,
  );
  final width = 2.48 * _isometricY * source.width / source.height;
  final spring = frame == 3;
  final running = frame == 1;
  final rig = spring
      ? _inkAshleySpring
      : running
      ? _inkAshleyRun
      : _inkAshley;
  final phase = _stridePhase(stride, rig.strideMetres, animationLead);
  final travel = frame <= 1 ? stride?.strength ?? 0.0 : 0.0;
  final springRecoil = spring ? _inkEase(1 - springRemaining / .28) : 0.0;
  final motion = frame > 1
      ? null
      : _inkWeaponMotion(
          weapon,
          _ashleyGrips[frame],
          attackElapsed,
          preparingAttack,
        );
  final pose = Rect.fromLTWH(-width * (spring ? .42 : .51), -2.48, width, 2.48);
  _inkActorSprite(
    canvas,
    atlas,
    source,
    pose,
    Paint()..filterQuality = FilterQuality.medium,
    rig,
    phase: phase,
    strength: travel * (motion?.strideWeight ?? 1),
    compress: _stepCompression(phase) * travel + (motion?.brace ?? 0) * .018,
    clothFlow: travel * (running ? .85 : .34),
    recoilArm: springRecoil,
    running: running,
    handMotion: motion,
  );
  if ((frame <= 1 || spring) &&
      weapon != LiteWeapon.guanti &&
      !releasingChakram) {
    final grip = spring ? const Offset(.316, .502) : _ashleyGrips[frame].pivot;
    _paintAshleyWeapon(canvas, gear, weapon, aim, pose, grip, motion);
  }
}

void _paintPlagueForm(
  Canvas canvas,
  LiteWeapon weapon,
  ui.Image? gear,
  LiteStride? stride,
  double time,
  bool fallen,
  bool giant,
  Offset aim,
) {
  if (fallen) canvas.rotate(-1.25);
  if (giant) canvas.scale(1.57);
  canvas.translate(0, math.sin(time * 3.4) * .019);
  const cloak = Color(0xff363040);
  const edge = Color(0xff655267);
  const bone = Color(0xffd1b894);
  const glint = Color(0xffaef3ae);
  if (giant) {
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.scale(side, 1);
      canvas.rotate(side * math.sin(time * 8) * .10);
      _poly(
        canvas,
        const [
          Offset(0, -1.21),
          Offset(.68, -2.19),
          Offset(1.49, -2.25),
          Offset(1.20, -1.93),
          Offset(1.79, -2.02),
          Offset(1.36, -1.53),
          Offset(1.74, -1.64),
          Offset(1.22, -1.02),
          Offset(1.52, -1.15),
          Offset(.90, -.70),
          Offset(.27, -.82),
        ],
        cloak,
        stroke: _ink,
      );
      _poly(canvas, const [
        Offset(.27, -1.28),
        Offset(.67, -2.04),
        Offset(1.38, -2.17),
        Offset(.79, -1.85),
        Offset(.65, -1.32),
      ], edge);
      canvas.restore();
    }
  }
  final step =
      math.sin((stride?.distance ?? 0) * 8) * (stride?.strength ?? 0) * .19;
  for (final side in [-1.0, 1.0]) {
    final foot = Offset(side * .23 + side * step, -.03);
    _poly(canvas, [
      Offset(side * .13, -.88),
      Offset(side * .32, -.85),
      foot + const Offset(.16, -.09),
      foot + const Offset(.21, .02),
      foot + const Offset(-.12, .02),
    ], _ink);
  }
  _poly(
    canvas,
    const [
      Offset(-.32, -1.49),
      Offset(.12, -1.58),
      Offset(.44, -1.37),
      Offset(.34, -.87),
      Offset(.55, -.13),
      Offset(.18, -.25),
      Offset(.04, -.09),
      Offset(-.15, -.41),
      Offset(-.55, -.22),
      Offset(-.37, -.79),
      Offset(-.51, -1.11),
    ],
    cloak,
    stroke: _ink,
  );
  _poly(canvas, const [
    Offset(-.39, -1.34),
    Offset(-.21, -1.45),
    Offset(.15, -1.29),
    Offset(.26, -.77),
    Offset(.11, -.86),
    Offset(-.09, -1.19),
    Offset(-.20, -.62),
  ], edge);
  _poly(canvas, const [
    Offset(-.34, -1.62),
    Offset(-.27, -2.06),
    Offset(.02, -2.19),
    Offset(.25, -2.08),
    Offset(.33, -1.84),
    Offset(.14, -1.54),
    Offset(-.18, -1.52),
  ], _ink);
  _poly(
    canvas,
    [
      const Offset(-.08, -1.98),
      const Offset(.21, -2.05),
      const Offset(.33, -1.91),
      Offset(giant ? .77 : .56, -1.71),
      const Offset(.49, -1.65),
      const Offset(.16, -1.71),
      const Offset(-.02, -1.83),
    ],
    bone,
    stroke: _ink,
    width: .043,
  );
  _poly(canvas, const [
    Offset(.12, -1.94),
    Offset(.27, -1.97),
    Offset(.29, -1.86),
    Offset(.14, -1.87),
  ], _ink);
  _oval(canvas, const Offset(.223, -1.917), .038, .024, glint);
  if (fallen || giant) return;
  canvas.save();
  canvas.translate(.38, -.94);
  canvas.rotate(aim.direction.clamp(-.65, .55));
  canvas.scale(.66);
  _holdWeapon(canvas, weapon, gear, glint, cloak);
  canvas.restore();
}

void _paintSkeleton(
  Canvas canvas,
  LiteClone clone,
  ui.Image? gear,
  double time,
) {
  if (clone.fallen) canvas.rotate(-1.25);
  const bone = Color(0xffdfcd9e);
  const shadow = Color(0xff69555e);
  final step = math.sin(clone.stride.distance * 8) * clone.stride.strength;
  void boneLine(Offset from, Offset to, [double width = .095]) {
    for (final (color, size) in [(_ink, width + .043), (bone, width)]) {
      canvas.drawLine(
        from,
        to,
        Paint()
          ..color = color
          ..strokeWidth = size
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  for (final side in [-1.0, 1.0]) {
    final knee = Offset(.18 * side + step * side * .12, -.38);
    boneLine(Offset(.11 * side, -.79), knee);
    boneLine(knee, Offset(.22 * side + step * side * .22, -.07));
  }
  boneLine(const Offset(0, -.75), const Offset(.03, -1.48), .12);
  for (var i = 0; i < 3; i++) {
    final at = -1.38 + i * .14;
    _oval(
      canvas,
      Offset(.026, at),
      .37 - i * .05,
      .12,
      shadow,
      stroke: bone,
      strokeWidth: .049,
    );
  }
  _oval(canvas, const Offset(.08, -1.65), .37, .40, bone, stroke: _ink);
  _oval(canvas, const Offset(.16, -1.68), .13, .08, _ink);
  _oval(canvas, const Offset(.18, -1.68), .048, .033, _active);
  _poly(canvas, const [
    Offset(.04, -1.53),
    Offset(.23, -1.53),
    Offset(.18, -1.46),
    Offset(.06, -1.46),
  ], shadow);
  final hand = Offset(.35 + clone.swing * .39, -1.07 - clone.swing * .48);
  boneLine(const Offset(-.14, -1.35), const Offset(-.25, -1.09));
  boneLine(const Offset(-.25, -1.09), const Offset(.13, -1.04));
  boneLine(const Offset(.13, -1.36), hand);
  canvas.save();
  canvas.translate(hand.dx, hand.dy);
  canvas.rotate(-.26 - clone.swing + math.sin(time * 2) * .025);
  canvas.scale(.72);
  _holdWeapon(canvas, clone.weapon, gear, bone, shadow);
  canvas.restore();
}

int? _nightHeroRow(LiteHero hero, bool unleashed) => switch (hero) {
  LiteHero.cavaliereLunare => 0,
  LiteHero.slimeBlu => 3,
  LiteHero.vampiro => unleashed ? 5 : 4,
  LiteHero.reGoblin => 8,
  LiteHero.lupoDiVaitern => 6,
  LiteHero.gablyn => 7,
  _ => null,
};

int? _nightEnemyRow(LiteEnemyKind kind) => switch (kind) {
  LiteEnemyKind.guardiaLunare => 1,
  LiteEnemyKind.guardianoLunare || LiteEnemyKind.custodeLunare => 2,
  LiteEnemyKind.eliteLunare => 0,
  LiteEnemyKind.lupoLunare => 6,
  LiteEnemyKind.gablyn => 7,
  LiteEnemyKind.reGoblin => 8,
  LiteEnemyKind.goblinColtello => 9,
  LiteEnemyKind.goblinFango || LiteEnemyKind.goblinColla => 10,
  _ => null,
};

void _paintNightLink(
  Canvas canvas,
  LiteRun run,
  LiteNightVisual night,
  math.Point<double> at,
  double time,
) {
  if (night.absorb <= 0 || night.targetId == null) return;
  final victim = run.enemies
      .where((enemy) => enemy.id == night.targetId && enemy.hp > 0)
      .firstOrNull;
  if (victim == null) return;
  final origin = _offset(at) - const Offset(0, .72);
  final tip = _offset(victim.position) - const Offset(0, .45);
  final sway = math.sin(time * 12) * .21;
  final bend = Offset.lerp(origin, tip, .55)! + Offset(0, sway - .18);
  _lines(canvas, [origin, bend, tip], const Color(0xdc14374e), .19);
  _lines(canvas, [origin, bend, tip], const Color(0xff81def4), .061);
  for (var i = 0; i < 4; i++) {
    final bead = Offset.lerp(tip, origin, (time * 2.2 + i * .25) % 1)!;
    canvas.drawCircle(bead, .058, Paint()..color = const Color(0xffb2f4ff));
  }
}

int? _newHeroRow(LiteHero hero, bool giant) => switch (hero) {
  LiteHero.curatorePeste => giant ? 1 : 0,
  LiteHero.pyrel => 6,
  LiteHero.lithra => 7,
  LiteHero.luce => 8,
  LiteHero.ombra => 9,
  LiteHero.doppelganger => 10,
  LiteHero.rasvyr => 4,
  _ => null,
};

int? _newCreatureRow(LiteEnemyKind kind) => switch (kind) {
  LiteEnemyKind.rasvyr => 4,
  LiteEnemyKind.orbryx => 5,
  _ => null,
};

int _newFrame(
  LiteStride? stride,
  double animationLead, {
  bool preparing = false,
  bool hitting = false,
}) {
  if (hitting) return 3;
  if (preparing) return 2;
  return _strideFrame(stride, 1.55, animationLead);
}

int _strideFrame(
  LiteStride? stride,
  double strideMetres,
  double animationLead,
) {
  if ((stride?.speed ?? 0) < .08 || (stride?.strength ?? 0) < .08) {
    return 0;
  }
  final phase = _stridePhase(stride, strideMetres, animationLead);
  return math.cos(phase * 2) < 0 ? 1 : 0;
}

void _newActor(
  Canvas canvas,
  ui.Image art,
  int row,
  int frame, {
  required double height,
  LiteStride? stride,
  double animationLead = 0,
  bool fallen = false,
  bool phantom = false,
  LiteEnemyKind? species,
  double? windup,
  bool dashing = false,
  double strike = 0,
  double hurt = 0,
  bool sunkenDefeat = false,
}) {
  final orbryx = species == LiteEnemyKind.orbryx;
  final rasvyr = species == LiteEnemyKind.rasvyr;
  final sunkenBody = fallen && sunkenDefeat;
  final bodyFrame = sunkenBody
      ? 2
      : orbryx
      ? _orbryxFrame(
          stride,
          animationLead,
          rolling: fallen || strike > 0 || dashing,
          braced: windup != null,
        )
      : rasvyr && dashing && frame < 3
      ? 1
      : frame;
  canvas.save();
  if (sunkenBody) {
    _settleSunkenBody(
      canvas,
      center: height * .32,
      rest: height * .19,
      tilt: .27,
      thickness: .56,
    );
  } else if (fallen) {
    canvas.rotate(1.24);
    canvas.scale(.73);
  } else if (species != null && _nightEnemyRow(species) != null) {
    _applyNightCreaturePose(
      canvas,
      species,
      stride,
      animationLead,
      windup: windup,
      strike: strike,
      hurt: hurt,
    );
  } else if (hurt > 0) {
    final recoil = (hurt / .18).clamp(0.0, 1.0);
    canvas.translate(-.16 * recoil, 0);
    canvas.rotate(-.095 * recoil);
  } else if (bodyFrame <= 1 && !rasvyr && !orbryx) {
    _groundedMotion(canvas, stride, animationLead, strideMetres: 1.55);
  }
  final dest = Rect.fromLTWH(
    -height * .75,
    -height * .967,
    height * 1.5,
    height,
  );
  final source = Rect.fromLTWH(360.0 * bodyFrame, 240.0 * row, 360, 240);
  final paint = Paint()
    ..filterQuality = FilterQuality.medium
    ..color = Color(phantom ? 0xc0ffffff : 0xffffffff);
  if (!fallen && rasvyr) {
    _paintRasvyrMotion(
      canvas,
      art,
      source,
      dest,
      paint,
      bodyFrame,
      stride,
      animationLead,
      strike: strike,
      windup: windup,
      dashing: dashing,
    );
  } else if (!fallen && orbryx) {
    _paintOrbryxMotion(
      canvas,
      art,
      source,
      dest,
      paint,
      bodyFrame,
      stride,
      animationLead,
      windup: windup,
      strike: strike,
    );
  } else {
    canvas.drawImageRect(art, source, dest, paint);
  }
  canvas.restore();
}

void _paintFissure(
  Canvas canvas,
  ui.Picture floor,
  LiteCombatImpact impact,
  double time,
) {
  final from = _offset(impact.position);
  final end = _offset(impact.end!);
  final span = end - from;
  final distance = span.distance;
  if (distance < .1) return;
  final side = Offset(-span.dy, span.dx) / distance;
  final age = time - impact.time;
  final progress = (age / .13).clamp(.10, 1.0);
  final alpha = ((LiteRun.combatImpactDuration - age) / .29).clamp(0.0, 1.0);
  if (alpha == 0) return;
  final random = math.Random(impact.subjectId);
  final rim = <Offset>[];
  final far = <Offset>[];
  for (var i = 0; i <= 12; i++) {
    final t = i / 12;
    final at = from + span * (progress * t);
    final width =
        math.pow(math.sin(math.pi * t), .7) * (.20 + random.nextDouble() * .36);
    rim.add(at + side * width);
    far.add(at - side * (width * .78));
  }
  final gap = [...rim, ...far.reversed];
  _poly(canvas, gap, _ink.withValues(alpha: alpha * .93));
  final edge = [
    for (var i = 0; i < rim.length; i++)
      rim[i] +
          side *
              (i == 0 || i == rim.length - 1
                  ? 0
                  : .13 + random.nextDouble() * .36),
  ];
  final lips = [...rim, ...edge.reversed];
  final cut = Path()..addPolygon(lips, true);
  canvas.save();
  canvas.clipPath(cut);
  canvas.translate(side.dx * .22, side.dy * .22 - .15);
  canvas.drawPicture(floor);
  canvas.restore();
  for (var i = 1; i < rim.length - 1; i++) {
    final seam = Offset.lerp(rim[i], far[i], .72)!;
    final next = Offset.lerp(rim[i + 1], far[i + 1], .43)!;
    _poly(
      canvas,
      [rim[i], rim[i + 1], next, seam],
      (i.isEven ? const Color(0xff352833) : const Color(0xff291c2c)).withValues(
        alpha: alpha * .91,
      ),
    );
    if (i.isEven) {
      _lines(
        canvas,
        [rim[i], Offset.lerp(rim[i], seam, .72)!],
        const Color(0xff7f635c).withValues(alpha: alpha * .72),
        .034,
      );
    }
  }
  _lines(canvas, rim, const Color(0xff4e3d47).withValues(alpha: alpha), .068);
  _lines(
    canvas,
    edge,
    const Color(0xffb3a28d).withValues(alpha: alpha * .70),
    .036,
  );
  for (var i = 2; i < rim.length - 1; i += 2) {
    final at = rim[i];
    _lines(
      canvas,
      [at, at + side * .42 - span / 32, at + side * .71 - span / 28],
      _ink.withValues(alpha: alpha * .81),
      .054,
    );
  }
}

void _bombBurst(Canvas canvas, Offset at, double age) {
  final progress = (age / .44).clamp(0.0, 1.0);
  if (progress >= 1) return;
  final radius = 2.65 * math.sqrt(progress);
  _oval(
    canvas,
    at,
    radius,
    radius,
    _ember.withValues(alpha: .16 * (1 - progress)),
    stroke: _sand.withValues(alpha: .8 * (1 - progress)),
    strokeWidth: .12,
  );
  for (var i = 0; i < 12; i++) {
    final angle = i * math.pi / 6;
    final dir = Offset(math.cos(angle), math.sin(angle));
    _lines(
      canvas,
      [at + dir * (radius * .48), at + dir * (radius * 1.13)],
      _ember.withValues(alpha: .9 * (1 - progress)),
      .06,
    );
  }
}

void _animalSprite(
  Canvas canvas,
  ui.Image art,
  LiteAnimal animal,
  LiteStride? stride,
  double animationLead,
  bool attacking,
  bool talent, {
  bool hero = false,
  bool fallen = false,
  int? frameOverride,
}) {
  final side = art.width / 4.0;
  final frame =
      frameOverride ??
      (talent
          ? 3
          : attacking
          ? 2
          : _strideFrame(stride, .92, animationLead));
  final size = hero ? 2.4 : 1.47;
  canvas.save();
  if (fallen) {
    canvas.rotate(-.68);
  } else if (!attacking && !talent) {
    _groundedMotion(canvas, stride, animationLead, strideMetres: .92);
  }
  canvas.drawImageRect(
    art,
    Rect.fromLTWH(frame * side, animal.index * side, side, side),
    Rect.fromLTWH(-size / 2, -size, size, size),
    Paint()..filterQuality = FilterQuality.medium,
  );
  canvas.restore();
}

void _hero(
  Canvas canvas,
  OculumLiteAppearance appearance,
  LiteWeapon equipment,
  double time, {
  required LiteHero hero,
  bool playable = false,
  _HeroSprites sprites = const _HeroSprites(),
  LiteMimicForm? mimic,
  LiteNightVisual? night,
  bool preparingTalent = false,
  double springRemaining = 0,
  double? actorIdleAge,
  bool briganteOpen = false,
  double punchPose = 0,
  ui.Image? gearArt,
  LiteWeapon? fusedWeapon,
  ui.Image? stareyesArt,
  bool blocking = false,
  ui.Image? figureArt,
  ui.Image? poseArt,
  ui.Image? heads,
  bool clone = false,
  bool phantom = false,
  bool dashing = false,
  bool chakramAway = false,
  double dashRemaining = 0,
  bool fallen = false,
  double? fallAge,
  bool giant = false,
  double plagueGrowth = 0,
  bool front = true,
  bool moving = false,
  LiteStride? stride,
  double animationLead = 0,
  bool preparingAttack = false,
  double? attackElapsed,
  double? releaseAge,
  double openAge = -1,
  Offset aiming = const Offset(.9, .08),
}) {
  if (sprites.hires case final sprite? when hero == LiteHero.hires) {
    _paintHiresActor(
      canvas,
      sprite,
      aiming,
      time,
      moving: moving,
      dashing: dashing,
      fallen: fallen,
      winding: preparingAttack || preparingTalent,
    );
    return;
  }
  if (hero == LiteHero.brigantePet && _paintBriganteActor(
    canvas, sprites, figureArt, stride, animationLead,
    fallen: fallen, dashing: dashing, preparingAttack: preparingAttack,
    preparingTalent: preparingTalent, inOpen: briganteOpen,
    springRemaining: springRemaining, openAge: openAge,
    releaseAge: releaseAge, idleAge: actorIdleAge,
  )) return;
  final holdsEquipment =
      mimic == null &&
      switch (hero) {
        LiteHero.evasore ||
        LiteHero.duplicatore ||
        LiteHero.ashley ||
        LiteHero.scostubandito ||
        LiteHero.granScostumato ||
        LiteHero.curatorePeste ||
        LiteHero.pyrel ||
        LiteHero.lithra ||
        LiteHero.luce ||
        LiteHero.ombra ||
        LiteHero.cavaliereLunare ||
        LiteHero.reGoblin ||
        LiteHero.guardiaSolare ||
        LiteHero.eliteSolare ||
        LiteHero.guardianoSolare ||
        LiteHero.demoneMaggiore ||
        LiteHero.diavolo ||
        LiteHero.vedettaEiva ||
        LiteHero.pysciwarden ||
        LiteHero.lusierTre ||
        LiteHero.fabbro ||
        LiteHero.gablyn ||
        LiteHero.funerys => true,
        LiteHero.vampiro =>
          (night?.sanguine ?? 0) <= 0 && (night?.bat ?? 0) <= 0,
        _ => false,
      };
  final weapon = holdsEquipment ? equipment.moveset : LiteWeapon.guanti;
  final wearingGauntlets = holdsEquipment && _wearsHandEquipment(equipment);
  final useStareyesHandRig = holdsEquipment &&
      _usesStareyesHandRig(hero, equipment, fusedWeapon);
  final usingStareyesOffHand = useStareyesHandRig &&
      fusedWeapon == LiteWeapon.stareyes &&
      stareyesArt != null && !fallen && !blocking;
  final age = releaseAge ?? (preparingAttack ? null : attackElapsed);
  final weaponStrike = math.max(0.0, .24 - (age ?? .24));
  final strike = liteMilestoneHeirs.contains(hero)
      ? math.max(
          weaponStrike,
          math.max(
            springRemaining * .8,
            openAge >= 0 ? math.max(0.0, .24 - openAge) : 0.0,
          ),
        )
      : weaponStrike;
  final openRelease = openAge >= 0 && openAge < .16;
  final openRecovery = openAge >= .16 && openAge < .33;
  final corePose = mimic == null && !useStareyesHandRig
      ? _CoreHeroMotion.forHero(
          hero, equipment, appearance, plagueGrowth, night: night,
        )
      : null;
  if (sprites.coreMotion[corePose] case final atlas? when corePose != null) {
    _paintCoreHeroMotion(
      canvas,
      corePose,
      atlas,
      stride,
      animationLead,
      fallen: fallen,
      dashing: dashing,
      winding: preparingAttack || preparingTalent,
      striking: weaponStrike > 0 || hero == LiteHero.slimeBlu &&
          (night?.absorb ?? 0) > 0,
      hurt: fallAge != null && fallAge >= 0 && fallAge < .15,
      opening: openRelease || hero == LiteHero.evasore && dashing && phantom,
      releaseAge: age ?? 0,
      phantom: phantom,
      clone: clone,
      hovering: hero == LiteHero.vampiro,
      time: time,
    );
    return;
  }
  if (LiteErrato.forHero(hero) case final wrong?) {
    if (sprites.erratoMotion case final atlas?) {
      _paintErratoMotion(
        canvas,
        atlas,
        wrong,
        stride ?? LiteStride(),
        time,
        casting:
            preparingAttack ||
            preparingTalent ||
            weaponStrike > 0 ||
            openRelease,
        fallen: fallen,
      );
      return;
    }
  }
  if (hero == LiteHero.assassino) {
    final tactical = _assassinTacticalLook(appearance, equipment);
    final art = tactical
        ? sprites.assassinTacticalMotion
        : sprites.assassinMotion;
    if (art case final atlas?) {
      _paintAssassin(
        canvas,
        atlas,
        stride,
        animationLead,
        moving: moving,
        dashing: dashing,
        winding: preparingAttack || preparingTalent,
        fallen: fallen,
        phantom: clone || phantom,
        tactical: tactical,
        strike: weaponStrike,
        openAge: openAge,
        impactAge: fallAge,
      );
    }
    return;
  }
  final bodyKind = mimic?.kind ?? _solarColossusForHero(hero) ?? hero.sprite;
  if (sprites.bestiary[bodyKind] case final atlas?
      when bodyKind != null && _solarColossusArt.containsKey(bodyKind)) {
    final mace = (night?.solarMace ?? 0) > 0;
    final mantle = (night?.solarMantle ?? 0) > 0;
    _paintSolarColossus(
      canvas,
      atlas,
      bodyKind,
      stride,
      animationLead,
      fallen: fallen,
      dashing: dashing,
      winding: preparingAttack,
      striking: weaponStrike > 0 || openRelease,
      hurt: fallAge != null && fallAge >= 0 && fallAge < .15,
      mantle: mantle,
      mace: mace,
      maceAtlas: sprites.solarMace,
      hero: true,
      phantom: phantom,
    );
    return;
  }
  if (sprites.bestiary[bodyKind] case final atlas?
      when bodyKind != null && _forestPosteaMotionArt.containsKey(bodyKind)) {
    _paintForestPosteaMotion(
      canvas,
      atlas,
      bodyKind,
      stride,
      time,
      animationLead,
      fallen: fallen,
      dashing: dashing,
      winding: preparingAttack || preparingTalent,
      striking: weaponStrike > 0,
      hurt: fallAge != null && fallAge >= 0 && fallAge < .15,
      opening: openRelease,
      phantom: phantom,
    );
    return;
  }
  if (sprites.costruttoGait case final atlas?
      when bodyKind == LiteEnemyKind.costrutto) {
    _paintCostruttoMinore(
      canvas,
      atlas,
      stride,
      animationLead,
      fallen: fallen,
      fallProgress: ((fallAge ?? .53) / .53).clamp(0, 1),
      winding: preparingAttack || preparingTalent || openRecovery,
      release: openRelease
          ? math.max(.16 - openAge, weaponStrike)
          : weaponStrike,
      dashing: dashing,
    );
    return;
  }
  if (bodyKind == LiteEnemyKind.miruscyrus &&
      sprites.bestiary[bodyKind] != null) {
    _paintMiruscyrus(
      canvas,
      sprites.bestiary[bodyKind]!,
      stride,
      animationLead,
      fallen: fallen,
      fallProgress: ((fallAge ?? .53) / .53).clamp(0, 1),
      dashing: dashing,
      winding: preparingAttack || preparingTalent,
      release: weaponStrike,
    );
    return;
  }
  if (sprites.bestiary[bodyKind] case final atlas?
      when bodyKind == LiteEnemyKind.solrel) {
    _paintSolrel(
      canvas,
      atlas,
      stride,
      time,
      animationLead,
      fallen: fallen,
      dashing: dashing,
      winding: preparingAttack || preparingTalent || openRecovery,
      release: openRelease
          ? math.max(.20 - openAge, weaponStrike)
          : weaponStrike,
    );
    return;
  }
  if (sprites.bestiary[bodyKind] case final atlas?
      when bodyKind == LiteEnemyKind.pustryth) {
    _paintPustryth(
      canvas,
      atlas,
      stride,
      animationLead,
      fallen: fallen,
      fallProgress: ((fallAge ?? .53) / .53).clamp(0, 1),
      dashing: dashing,
      windup: preparingAttack ? .43 : 0,
      release: math.max(
        weaponStrike,
        math.max(springRemaining * .86, openRelease ? .24 - openAge : 0.0),
      ),
      hurt: math.max(0.0, .18 - (fallAge ?? .18)),
    );
    return;
  }
  if (bodyKind != null && bodyKind.canonicalLiveries.isNotEmpty) {
    if (sprites.bestiary[bodyKind] case final atlas?) {
      _paintCanonicalCreature(
        canvas,
        atlas,
        bodyKind,
        stride,
        time,
        animationLead,
        fallen: fallen,
        windup: preparingAttack ? .5 : 0,
        release: weaponStrike,
        fleeing: dashing,
      );
    }
    return;
  }
  if (bodyKind != LiteEnemyKind.miruscyrus &&
      OculumLiteArena.bestiaryBodies.containsKey(bodyKind)) {
    if (sprites.bestiary[bodyKind] case final atlas?) {
      _paintBestiaryBody(
        canvas,
        atlas,
        bodyKind!,
        stride,
        time,
        animationLead,
        fallen: fallen,
        dashing: dashing,
        striking: weaponStrike > 0 || preparingTalent || openRelease,
        quiet: stride?.walking == true,
      );
    }
    return;
  }
  if (_RosterFinisher.forHero(hero) case final finish?) {
    final charge = preparingAttack && weapon.chargeSeconds > 0
        ? (attackElapsed ?? 0) / weapon.chargeSeconds
        : null;
    if (_paintRosterFinish(
      canvas,
      sprites.rosterFinish,
      finish,
      height: finish.height(hero: true),
      fallen: fallen,
      fallAge: fallAge,
      charge: charge,
    )) {
      return;
    }
  }
  final smithTechnique = preparingTalent || openRelease || openRecovery;
  if (sprites.smithBow case final poses?
      when hero == LiteHero.fabbro &&
          equipment == LiteWeapon.arco &&
          !smithTechnique) {
    _paintSmithBow(
      canvas,
      poses,
      sprites.smithFists,
      gearArt,
      stride,
      animationLead,
      fallen: fallen,
      dashing: dashing,
      drawing: preparingAttack,
      releasing: weaponStrike > 0,
    );
    return;
  }
  final smithUsesFists = equipment == LiteWeapon.guanti && !smithTechnique;
  final smithArt = smithUsesFists ? sprites.smithFists : sprites.smith;
  if (smithArt case final atlas? when hero == LiteHero.fabbro) {
    _paintAuthoredGait(
      canvas,
      atlas,
      stride,
      animationLead,
      fallen: fallen,
      dashing: dashing,
      windup: preparingAttack || openRelease,
      striking: strike > 0 || preparingTalent || openRecovery,
    );
    return;
  }
  if (sprites.forestGait case final atlas?
      when hero == LiteHero.babyForestDemon) {
    _paintCreatureGait(
      canvas,
      atlas,
      0,
      stride,
      animationLead,
      fallen: fallen,
      dashing: dashing,
      winding: preparingAttack || openRecovery,
      striking: strike > 0 || preparingTalent || openRelease,
    );
    return;
  }
  if (sprites.posteaGaits case final atlas? when _heroUsesPostea(hero)) {
    _paintCreatureGait(
      canvas,
      atlas,
      hero == LiteHero.ragnoSaldatore ? 0 : 4,
      stride,
      animationLead,
      fallen: fallen,
      height: 2.72,
      dashing: dashing,
      winding: preparingAttack || openRecovery,
      striking: strike > 0 || preparingTalent || openRelease,
    );
    return;
  }
  if (sprites.aerovyrGait case final atlas? when hero == LiteHero.aerovyr) {
    _paintAuthoredGait(
      canvas,
      atlas,
      stride,
      animationLead,
      fallen: fallen,
      dashing: dashing,
      windup: preparingAttack || openRecovery,
      striking: strike > 0 || preparingTalent || openRelease,
      height: 3.10,
    );
    return;
  }
  if (sprites.pysciGait case final atlas? when hero == LiteHero.pysciwarden) {
    _paintAuthoredGait(
      canvas,
      atlas,
      stride,
      animationLead,
      fallen: fallen,
      dashing: dashing,
      windup: preparingAttack || openRecovery,
      striking: strike > 0 || preparingTalent || openRelease,
      height: 2.88,
    );
    return;
  }
  if (hero == LiteHero.pysciwarden) return;
  if (sprites.funerysGait case final atlas? when hero == LiteHero.funerys) {
    _paintCreatureGait(
      canvas,
      atlas,
      0,
      stride,
      animationLead,
      height: 2.65,
      fallen: fallen,
      dashing: dashing,
      winding: preparingAttack,
      striking: strike > 0 || preparingTalent || openRelease,
    );
    // The full-body cels use the claws for support and attacks.
    return;
  }
  final third = sprites.third;
  final thirdIndex = _thirdHeroSprite(hero);
  if (third != null && thirdIndex != null) {
    final movingAtlas = sprites.thirdMotion;
    final thirdSpeed = stride?.speed ?? 0;
    final thirdStep =
        (((stride?.distance ?? 0) + thirdSpeed * animationLead) * 2.45)
            .floor()
            .isOdd;
    final strideFrame = thirdSpeed > .18 && thirdStep;
    if (!fallen &&
        movingAtlas != null &&
        (hero == LiteHero.vesanybel || hero == LiteHero.vedettaEiva) &&
        (dashing ||
            strike > 0 ||
            preparingTalent ||
            openRelease ||
            strideFrame)) {
      final base = hero == LiteHero.vesanybel ? 0 : 4;
      final pose = strike > 0 || preparingTalent || openRelease
          ? 3
          : dashing
          ? 2
          : thirdSpeed > 4
          ? 1
          : 0;
      _forgeCell(
        canvas,
        movingAtlas,
        base + pose,
        const Rect.fromLTWH(-1.49, -2.72, 2.98, 2.98),
      );
      return;
    }
    if (!fallen) {
      _groundedMotion(canvas, stride, animationLead, strideMetres: 1.74);
    }
    _paintThirdActor(
      canvas,
      third,
      thirdIndex,
      thirdIndex == 2 ? 1.95 : 2.23,
      time,
      0,
      charging: preparingAttack || preparingTalent,
      strike: openRelease ? .20 : strike,
      fallen: fallen,
    );
    return;
  }
  if (sprites.namedMotion[hero] case final motion?
      when mimic == null && punchPose <= 0) {
    if (_paintNamedHeroMotion(
      canvas,
      hero,
      motion,
      equipment,
      stride,
      animationLead,
      fallen: fallen,
      dashing: dashing,
      winding: preparingAttack,
      talent: preparingTalent,
      springRemaining: springRemaining,
      releaseAge: age,
    )) {
      return;
    }
  }
  final ashley = sprites.ashley;
  final releasingChakram =
      weapon == LiteWeapon.chakram && (chakramAway || (age ?? 1) < .18);
  if (hero == LiteHero.ashley && ashley != null) {
    final walking = stride?.walking ?? (stride?.speed ?? 0) <= 3.55;
    final walkAtlas = sprites.ashleyWalk;
    if (!fallen &&
        !dashing &&
        !preparingTalent &&
        walking &&
        stride != null &&
        stride.speed > .10 &&
        walkAtlas != null) {
      _paintAshleyWalk(
        canvas,
        walkAtlas,
        stride,
        animationLead,
        gearArt,
        equipment,
        aiming,
        preparingAttack: preparingAttack,
        attackElapsed: attackElapsed,
        releasingChakram: releasingChakram,
      );
      return;
    }
    if (fallen) {
      canvas.rotate(1.24);
      canvas.scale(.73);
    }
    _paintAshley(
      canvas,
      ashley,
      fallen
          ? 2
          : preparingTalent
          ? (springRemaining > .064 ? 3 : 2)
          : dashing || (moving && !walking)
          ? 1
          : 0,
      gearArt,
      equipment,
      aiming,
      stride: stride,
      animationLead: animationLead,
      springRemaining: springRemaining,
      attackElapsed: attackElapsed,
      preparingAttack: preparingAttack,
      releasingChakram: releasingChakram,
    );
    return;
  }
  final postea =
      _heroUsesPostea(hero) || (mimic != null && _usesPosteaAtlas(mimic.kind));
  final banditArt = postea ? sprites.postea : sprites.monsters;
  final newActors = sprites.newActors;
  final bossArt = sprites.boss;
  final nightActors = sprites.nightActors;
  final faunaActors = sprites.fauna;
  final mechanicalChicken = sprites.mechanical[appearance.inkFinish];
  final solarActors = sprites.solar;
  final infernalActors = sprites.infernal;
  if ((night?.veil ?? 0) > 0 && hero == LiteHero.slimeBlu) return;
  if ((night?.bat ?? 0) > 0 && hero == LiteHero.vampiro && !fallen) {
    if (faunaActors != null) {
      canvas.save();
      canvas.translate(0, -.29 + .12 * math.sin(time * 10));
      _animalSprite(
        canvas,
        faunaActors,
        LiteAnimal.pipistrello,
        null,
        animationLead,
        false,
        false,
        frameOverride: (time * 9.5).floor() % 2,
      );
      canvas.restore();
    }
    return;
  }
  if (sprites.devilBow case final poses?
      when hero == LiteHero.diavolo && equipment == LiteWeapon.arco) {
    _paintDevilBow(
      canvas,
      poses,
      sprites.devilBowGait,
      stride,
      animationLead,
      fallen: fallen,
      dashing: dashing,
      dashRemaining: dashRemaining,
      drawing: preparingAttack,
      releasing: weaponStrike > 0,
    );
    return;
  }
  final armedDemon = playable &&
      hero == LiteHero.demoneMaggiore &&
      equipment == LiteWeapon.doppieLame &&
      sprites.demonBlades != null &&
      mimic == null &&
      !fallen &&
      !preparingTalent &&
      !openRelease &&
      !openRecovery;
  final infernalGait = switch (hero) {
    LiteHero.sentinella => sprites.golemGait,
    LiteHero.diavolo => sprites.devilGait,
    LiteHero.demoneMaggiore => armedDemon ? sprites.demonBlades : sprites.demonGait,
    _ => null,
  };
  if (infernalGait != null) {
    // The first blade hits immediately. Show the guard between its release
    // and the follow-through instead of delaying either hit.
    final betweenBladeHits = armedDemon && preparingAttack && (age ?? 0) >= .04;
    _paintAuthoredGait(
      canvas,
      infernalGait,
      stride,
      animationLead,
      fallen: fallen,
      dashing: dashing && !betweenBladeHits,
      windup: preparingAttack || openRecovery,
      striking: !betweenBladeHits && (strike > 0 || preparingTalent || openRelease),
      height: hero == LiteHero.diavolo ? 3.0 : 2.85,
    );
    return;
  }
  if (sprites.lesserDemons case final atlas?
      when hero == LiteHero.demoneMinore || hero == LiteHero.demoneIntermedio) {
    _paintCreatureGait(
      canvas,
      atlas,
      hero == LiteHero.demoneMinore ? 0 : 4,
      stride,
      animationLead,
      fallen: fallen,
      dashing: dashing,
      winding: preparingAttack || openRecovery,
      striking: strike > 0 || preparingTalent || openRelease,
    );
    return;
  }
  if (hero.infernal && infernalActors != null) {
    final row = hero.index - LiteHero.demoneMinore.index;
    _solarActor(
      canvas,
      infernalActors,
      row,
      animationLead,
      stride,
      preparingAttack || preparingTalent ? .50 : 0,
      strike,
      0,
      hero: true,
      fallen: fallen,
      columns: 6,
    );
    return;
  }
  if (sprites.lusier case final atlas? when hero == LiteHero.lusierTre) {
    _paintLusier(
      canvas,
      atlas,
      stride,
      time,
      strike > 0 || preparingAttack,
      fallen,
    );
    return;
  }
  if (sprites.solarGaits case final atlas?
      when hero == LiteHero.guardiaSolare || hero == LiteHero.eliteSolare) {
    if (!fallen &&
        !dashing &&
        strike <= 0 &&
        !preparingAttack &&
        !preparingTalent &&
        !openRelease &&
        !openRecovery &&
        _paintSolarMarch(
          canvas,
          sprites.rosterFinish,
          elite: hero == LiteHero.eliteSolare,
          stride: stride,
          lead: animationLead,
          sprintSpeed: 4.3,
        )) {
      return;
    }
    _paintCreatureGait(
      canvas,
      atlas,
      hero == LiteHero.guardiaSolare ? 0 : 4,
      stride,
      animationLead,
      fallen: fallen,
      dashing: dashing,
      dashFrame: true,
      winding: preparingAttack || openRecovery,
      striking: strike > 0 || preparingTalent || openRelease,
    );
    return;
  }
  final solar = hero.solar ? hero.index - LiteHero.guardiaSolare.index : null;
  if (solar != null && solarActors != null) {
    _solarActor(
      canvas,
      solarActors,
      solar,
      animationLead,
      stride,
      preparingAttack || preparingTalent ? .5 : 0,
      strike,
      0,
      hero: true,
      fallen: fallen,
    );
    if ((night?.solarMace ?? 0) > 0) {
      _inkSlash(
        canvas,
        const Offset(.2, -.86),
        const Offset(.97, -1.64),
        const Color(0xffdfaa59),
        .12,
      );
      _poly(
        canvas,
        const [
          Offset(.86, -1.53),
          Offset(.84, -1.86),
          Offset(1.14, -1.94),
          Offset(1.29, -1.66),
        ],
        const Color(0xffedb96e),
        stroke: _ink,
      );
    }
    return;
  }
  if (hero == LiteHero.polloMeccanico && mechanicalChicken != null) {
    final frame = preparingTalent || punchPose > 0
        ? 3
        : strike > 0
        ? 2
        : _strideFrame(stride, 1.16, animationLead);
    final cellWidth = mechanicalChicken.width / 4;
    final cellHeight = mechanicalChicken.height * .72;
    final source = Rect.fromLTWH(
      cellWidth * frame,
      mechanicalChicken.height * .15,
      cellWidth,
      cellHeight,
    );
    const height = 2.28;
    final width = height * cellWidth / cellHeight;
    canvas.save();
    if (fallen) {
      canvas.rotate(-.68);
    } else if (frame <= 1) {
      _groundedMotion(canvas, stride, animationLead, strideMetres: 1.16);
    }
    canvas.drawImageRect(
      mechanicalChicken,
      source,
      Rect.fromLTWH(-width / 2, -height, width, height),
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
    return;
  }
  final animal = LiteAnimal.forHero(hero);
  final body = mimic == null ? animal : LiteAnimal.forCreature(mimic.kind);
  if (faunaActors != null && body != null) {
    _animalSprite(
      canvas,
      faunaActors,
      body,
      stride,
      animationLead,
      strike > 0,
      preparingTalent || punchPose > 0,
      hero: true,
      fallen: fallen,
    );
    return;
  }
  final nightRow = _nightHeroRow(hero, (night?.sanguine ?? 0) > 0);
  if (nightRow != null && nightActors != null) {
    final inBlood = nightRow == 5;
    if (inBlood) {
      _oval(
        canvas,
        Offset.zero,
        1.65,
        .98,
        const Color(0x49be274c),
        stroke: const Color(0xb6e34d68),
        strokeWidth: .04,
      );
    }
    final frame = _newFrame(
      stride,
      animationLead,
      preparing:
          hero == LiteHero.cavaliereLunare && preparingTalent ||
          preparingAttack ||
          openRecovery,
      hitting: (night?.absorb ?? 0) > 0 || strike > 0 || openRelease,
    );
    _newActor(
      canvas,
      nightActors,
      nightRow,
      frame,
      height: inBlood
          ? 3.24
          : hero == LiteHero.slimeBlu
          ? 1.45
          : 2.58,
      stride: stride,
      animationLead: animationLead,
      fallen: fallen,
      phantom: phantom,
    );
    if (hero == LiteHero.gablyn && !fallen) {
      _paintFrontierHeld(
        canvas,
        equipment,
        gearArt,
        const Offset(.42, -.83),
        aiming.direction,
        strike,
      );
    }
    return;
  }
  if (mimic != null) {
    if (sprites.solarGaits case final atlas?
        when mimic.kind == LiteEnemyKind.guardiaSolare ||
            mimic.kind == LiteEnemyKind.eliteSolare) {
      _paintCreatureGait(
        canvas,
        atlas,
        mimic.kind == LiteEnemyKind.guardiaSolare ? 0 : 4,
        stride,
        animationLead,
        fallen: fallen,
        dashing: dashing,
        dashFrame: true,
        winding: preparingAttack || openRecovery,
        striking: strike > 0 || preparingTalent || openRelease,
      );
      return;
    }
    if (_solarRow(mimic.kind) case final row? when solarActors != null) {
      _solarActor(
        canvas,
        solarActors,
        row,
        animationLead,
        stride,
        preparingAttack ? .5 : 0,
        strike,
        0,
        fallen: fallen,
      );
      return;
    }
    if (_RosterMotion.forEnemy(mimic.kind) case final motion?) {
      if (_paintRosterMotion(
            canvas,
            sprites.rosterMotion,
            motion,
            height: _enemyHeight(mimic.kind),
            stride: stride,
            lead: animationLead,
            sprintSpeed: 4.3,
            down: fallen,
            dashing: dashing,
            charging: preparingAttack || openRecovery,
            striking: strike > 0 || preparingTalent || openRelease,
            phantom: phantom,
          ) !=
          null) {
        return;
      }
      if (_paintLegacyRosterCreature(
        canvas,
        sprites,
        motion,
        height: _enemyHeight(mimic.kind),
        time: time,
        stride: stride,
        fallen: fallen,
        charging: preparingAttack || openRecovery,
        strike: strike,
      )) {
        return;
      }
    }
    final copied = _nightEnemyRow(mimic.kind);
    if (copied != null && nightActors != null) {
      _newActor(
        canvas,
        nightActors,
        copied,
        _newFrame(stride, animationLead, hitting: strike > 0),
        height: _enemyHeight(mimic.kind),
        stride: stride,
        animationLead: animationLead,
        fallen: fallen,
      );
      return;
    }
    final row = _newCreatureRow(mimic.kind);
    if (row != null && newActors != null) {
      _newActor(
        canvas,
        newActors,
        row,
        _newFrame(stride, animationLead, hitting: strike > 0),
        height: _enemyHeight(mimic.kind),
        stride: stride,
        animationLead: animationLead,
        species: mimic.kind,
        dashing: dashing,
        strike: strike,
        fallen: fallen,
      );
    } else if (banditArt == null ||
        !_paintMonster(
          canvas,
          banditArt,
          mimic.kind,
          0,
          stride ?? LiteStride(),
          time,
          animationLead,
          fallen: fallen,
          strike: strike,
        )) {
      _enemy(
        canvas,
        mimic.kind,
        fallen: fallen,
        time: time,
        cannonRaised: false,
      );
    }
    return;
  }
  if (hero == LiteHero.curatorePeste && newActors != null) {
    _paintPlagueCharacter(
      canvas,
      newActors,
      equipment,
      gearArt,
      aiming,
      stride,
      time,
      animationLead,
      growth: plagueGrowth,
      fallen: fallen,
      phantom: phantom,
      preparing: preparingAttack,
      attackElapsed: attackElapsed,
      releasingChakram: releasingChakram,
    );
    return;
  }
  final row = _newHeroRow(hero, giant);
  final motion = _RosterMotion.forHero(hero);
  final hasRosterPose =
      motion != null &&
      equipment == hero.fixedWeapon &&
      sprites.rosterMotion != null;
  if (row != null && (newActors != null || hasRosterPose)) {
    final striking = strike > 0;
    final frame = _newFrame(
      stride,
      animationLead,
      preparing: preparingAttack || openRecovery,
      hitting: striking || preparingTalent || openRelease,
    );
    final height = giant ? 3.67 : 2.46;
    canvas.save();
    final rosterPose = hasRosterPose
        ? _paintRosterMotion(
            canvas,
            sprites.rosterMotion,
            motion,
            height: height,
            stride: stride,
            lead: animationLead,
            sprintSpeed: 4.30,
            down: fallen,
            dashing: dashing,
            charging: preparingAttack || openRecovery,
            striking: striking || preparingTalent || openRelease,
            phantom: phantom,
          )
        : null;
    if (rosterPose == null && newActors != null) {
      if (!fallen && frame <= 1) {
        _groundedMotion(canvas, stride, animationLead, strideMetres: 1.55);
      }
      _newActor(
        canvas,
        newActors,
        row,
        frame,
        height: height,
        fallen: fallen,
        phantom: phantom,
        species: hero == LiteHero.rasvyr ? LiteEnemyKind.rasvyr : null,
        strike: strike,
      );
    }
    // Pyrel's authored Scettro is already part of the roster cel.
    final kitWeapon =
        (hero == LiteHero.pyrel && rosterPose == null) ||
        (hero != LiteHero.doppelganger && weapon != hero.fixedWeapon);
    if (holdsEquipment &&
        kitWeapon &&
        !giant &&
        !fallen &&
        !preparingTalent &&
        !releasingChakram) {
      canvas.save();
      canvas.translate(frame == 3 ? .52 : .31, -.94);
      canvas.rotate(-.21 + aiming.dy.clamp(-1.0, 1.0) * .31);
      canvas.scale(.73);
      _holdWeapon(canvas, equipment, gearArt, const Color(0xffa48d73), _ink);
      canvas.restore();
    }
    canvas.restore();
    return;
  }
  if (sprites.veyMotion case final atlas? when hero == LiteHero.veyrth) {
    final speed = stride?.speed ?? 0;
    final phase = (time * (speed > 3.7 ? 8 : 4.5)).floor().isEven;
    final pose = strike > 0 || preparingTalent || openRelease
        ? 7
        : preparingAttack || openRecovery
        ? 6
        : dashing
        ? 5
        : speed > 3.7
        ? (phase ? 3 : 4)
        : speed > .15
        ? (phase ? 1 : 2)
        : 0;
    if (fallen) {
      canvas.rotate(.85);
      canvas.scale(.76);
    }
    _forgeCell(
      canvas,
      atlas,
      pose,
      const Rect.fromLTWH(-1.80, -3.08, 3.6, 3.6),
    );
    return;
  }
  if (hero == LiteHero.veyrth && bossArt != null) {
    final scale = bossArt.width / 896;
    _inkActorSprite(
      canvas,
      bossArt,
      Rect.fromLTWH(8 * scale, 136 * scale, 432 * scale, 304 * scale),
      const Rect.fromLTWH(-1.75, -2.42, 3.5, 2.46),
      Paint()..filterQuality = FilterQuality.medium,
      _inkVeyrth,
      phase: time * 5,
      strength: moving ? .82 : .44,
      grounded: false,
      anticipation: preparingAttack ? .8 : 0,
      strike: strike * 2.7,
    );
    return;
  }
  if (hero == LiteHero.curatorePeste) {
    _paintPlagueForm(
      canvas,
      weapon,
      gearArt,
      stride,
      time,
      fallen,
      giant,
      aiming,
    );
    return;
  }
  if (hero.sprite case final kind?) {
    final isBandit = hero == LiteHero.scostubandito;
    final swinging = !fallen && punchPose > 0;
    if (swinging) canvas.translate(.19 * (punchPose / .24), 0);
    if (banditArt == null ||
        !_paintMonster(
          canvas,
          banditArt,
          kind,
          0,
          stride ?? LiteStride(),
          time,
          animationLead,
          fallen: fallen,
          strike: math.max(strike, punchPose),
          windup: hero == LiteHero.granScostumato && preparingAttack
              ? .16
              : null,
          banditGaits: sprites.banditGaits,
          hideRifleBarrel:
              isBandit &&
              !fallen &&
              (swinging || weapon != LiteWeapon.fucileScostubandito),
        )) {
      _enemy(canvas, kind, fallen: fallen, time: time, cannonRaised: false);
    }
    if (holdsEquipment &&
        !fallen &&
        !swinging &&
        !releasingChakram &&
        hero != LiteHero.granScostumato &&
        (isBandit
            ? weapon != LiteWeapon.fucileScostubandito
            : weapon != hero.fixedWeapon)) {
      canvas.save();
      canvas.translate(.54, -.86);
      canvas.rotate(aiming.direction.clamp(-.48, .48));
      canvas.scale(.54);
      _holdWeapon(canvas, equipment, gearArt, _sand, _ink);
      canvas.restore();
    }
    return;
  }
  if (fallen) {
    canvas.translate(-.28, -.08);
    canvas.rotate(-1.30);
    canvas.scale(.86);
  } else if (attackElapsed != null &&
      aiming.distanceSquared > .001 &&
      !(poseArt != null && hero == LiteHero.duplicatore &&
          _hasClonatoreWeaponCel(equipment) && !useStareyesHandRig)) {
    final direction = aiming / aiming.distance;
    if (preparingAttack) {
      final hold = (attackElapsed / .42).clamp(0.0, 1.0);
      canvas.translate(-direction.dx * .13 * hold, -direction.dy * .10 * hold);
      canvas.rotate(-.075 * hold);
    } else {
      final impulse = (1 - (age ?? .19) / .19).clamp(0.0, 1.0);
      final thrust =
          weapon == LiteWeapon.carabinaImpulsi ||
              weapon == LiteWeapon.balestraRunica
          ? -.13
          : .23;
      canvas.translate(
        direction.dx * thrust * impulse,
        direction.dy * thrust * impulse,
      );
      canvas.rotate(.075 * impulse);
    }
  }
  if (poseArt != null && hero == LiteHero.duplicatore &&
      _hasClonatoreWeaponCel(equipment) && !useStareyesHandRig) {
    _paintClonatorePose(
      canvas,
      poseArt,
      heads,
      weapon,
      appearance,
      spectral: clone || phantom,
      chakramArt: gearArt,
      chakramAway: releasingChakram || chakramAway,
      attackElapsed: attackElapsed,
      preparingAttack: preparingAttack,
      stride: stride,
      animationLead: animationLead,
    );
    return;
  }
  final ghost = clone || phantom;
  final lean = hero == LiteHero.evasore;
  final outfit = appearance.outfit;
  final armored = outfit == OculumLiteOutfit.cuirass;
  final cloaked = outfit == OculumLiteOutfit.cloak;
  final cadence = _stridePhase(stride, 1.65, animationLead);
  final pace = fallen ? 0.0 : stride?.strength ?? 0;
  final walkSwing = math.sin(cadence) * pace * .22;
  final breath = fallen
      ? 0.0
      : math.sin(time * 3.4) * .014 * (1 - pace) +
            _stepCompression(cadence) * pace * 1.6;
  final trim = ghost ? const Color(0xffd0b5ee) : appearance.accent;
  Color spirit(Color color) => ghost
      ? Color.lerp(
          color,
          const Color(0xff7b5fa5),
          clone ? .65 : .42,
        )!.withValues(alpha: clone ? .78 : .84)
      : color;
  final edge = ghost ? const Color(0xff423054) : _actorInk;
  final cloth = spirit(
    figureArt == null
        ? appearance.cloth
        : lean
        ? const Color(0xff51524b)
        : const Color(0xff59404d),
  );
  final light = Color.lerp(cloth, trim, .29)!;
  final fold = Color.lerp(cloth, _actorInk, .68)!;
  final skin = spirit(appearance.skin);
  final shadeSkin = Color.lerp(skin, const Color(0xff522b30), .55)!;
  final hair = spirit(appearance.hair);
  final hairGlint = Color.lerp(hair, trim, .25)!;
  final boot = spirit(_bootLeather);
  final bootEdge = spirit(_rimLeather);
  final shoulders = lean
      ? .31
      : armored
      ? .47
      : .40;
  final hip = lean ? -.05 : -.035;
  final shift = lean ? .115 : .018;
  final crown = (lean ? -1.99 : -2.10) + breath;
  final neck = (lean ? -1.43 : -1.51) + breath;
  final nearShoulder = figureArt == null
      ? Offset(shoulders + shift, neck + .23)
      : lean
      ? const Offset(.13, -1.37)
      : const Offset(.27, -1.37);
  final farShoulder = figureArt == null
      ? Offset(-shoulders + shift * .55, neck + .27)
      : lean
      ? const Offset(-.30, -1.40)
      : const Offset(-.26, -1.37);
  final heading = math.atan2(aiming.dy, aiming.dx).clamp(-.57, .48).toDouble();
  final swing = (1 - (age ?? .24) / .24).clamp(0.0, 1.0);
  final chargedImpact = (1 - (age ?? .20) / .20).clamp(0.0, 1.0);
  final bowRelease = weapon == LiteWeapon.arco && swing > .17;
  final bowDraw = Offset(-.55 + swing * .30, -.024 - swing * .05);
  final throwing = equipment.returns &&
      (swing > .22 || weapon == LiteWeapon.chakram && chakramAway);
  final (nearGrip, farGrip, angle, offAngle) = switch (weapon) {
    LiteWeapon.arco => (
      Offset(.87 - swing * .06, -1.29 + breath),
      Offset.zero,
      heading,
      0.0,
    ),
    LiteWeapon.carabinaImpulsi ||
    LiteWeapon.balestraRunica ||
    LiteWeapon.fucileScostubandito ||
    LiteWeapon.pistolaRicognitore => (
      Offset(.14 - chargedImpact * .09, -1.26 + breath),
      Offset.zero,
      heading - (preparingAttack ? .06 : .03) - chargedImpact * .18,
      0.0,
    ),
    LiteWeapon.falceRunica || LiteWeapon.piccaOssidiana => (
      Offset(.26 + swing * .42, -.83 - swing * .16 + breath),
      Offset.zero,
      heading * .45 - .92 + swing * 1.61,
      0.0,
    ),
    LiteWeapon.spadaScudo || LiteWeapon.stareyes => (
      Offset(.36 + swing * .48, -.99 - swing * .07 + breath),
      Offset(-.46 + swing * .16, -1.02 + breath),
      heading * .78 - .55 + swing * .97,
      -.12,
    ),
    LiteWeapon.doppieLame => (
      Offset(.54 + swing * .31, -1.10 + swing * .21 + breath),
      Offset(-.35 + (preparingAttack ? 0 : swing * .82), -.81 + breath),
      heading * .60 - .25 + swing * .93,
      preparingAttack ? 2.2 : 2.2 - swing * 1.92,
    ),
    LiteWeapon.guanti => (
      Offset(
        (preparingAttack ? .25 : .47) + chargedImpact * .55,
        (preparingAttack ? -1.00 : -1.24) + breath,
      ),
      wearingGauntlets
          ? Offset(-.32 + chargedImpact * .14, -1.21 + breath)
          : Offset(-.22 + chargedImpact * .14, -1.13 + breath),
      heading * .66 - .40 + chargedImpact * .52,
      -2.22,
    ),
    LiteWeapon.scettro => (
      Offset(.45 + swing * .23, -.89 - swing * .36 + breath),
      Offset(-.43, -.87 + breath),
      -1.19 + swing * 1.24 + heading * .62,
      0.0,
    ),
    LiteWeapon.chakram => (
      Offset(.36 + swing * .62, -1.32 + swing * .19 + breath),
      Offset(-.42 - swing * .16, -.95 + breath),
      heading * .75 - .49 + swing * 1.28,
      0.0,
    ),
    LiteWeapon.boomerang => (
      Offset(.37 + swing * .52, -1.40 + swing * .28 + breath),
      Offset(-.42, -.90 + breath),
      heading * .64 - .64 + swing * .88,
      0.0,
    ),
    _ => (const Offset(.65, -1.16), const Offset(-.36, -.91), heading, 0.0),
  };
  // These contacts use the weapon's own rotated frame, so both hands stay on
  // the bowstring, barrel or shaft when the character aims or changes stance.
  final support = switch (weapon) {
    LiteWeapon.arco =>
      nearGrip +
          _rotated(
            gearArt == null ? bowDraw - const Offset(.14, -.03) : bowDraw,
            angle,
          ),
    LiteWeapon.carabinaImpulsi ||
    LiteWeapon.balestraRunica ||
    LiteWeapon.fucileScostubandito ||
    LiteWeapon.falceRunica ||
    LiteWeapon.piccaOssidiana =>
      nearGrip + _rotated(_weaponSupport(equipment, gearArt), angle),
    _ => farGrip,
  };
  final crossBodyGrip =
      weapon == LiteWeapon.arco ||
      weapon == LiteWeapon.carabinaImpulsi ||
      weapon == LiteWeapon.balestraRunica ||
      weapon == LiteWeapon.fucileScostubandito ||
      weapon == LiteWeapon.falceRunica ||
      weapon == LiteWeapon.piccaOssidiana;

  if (ghost) {
    _oval(
      canvas,
      const Offset(0, .01),
      1.34,
      .42,
      const Color(0x419c73d3),
      stroke: const Color(0xff72549c),
    );
    if (phantom) {
      _dryBrush(
        canvas,
        const Offset(-.82, -.37),
        const Offset(-.04, -.15),
        const Offset(-.43, .12),
        _active.withValues(alpha: .72),
        9,
        width: .047,
      );
    }
  }

  final farElbow = switch (weapon) {
    LiteWeapon.guanti when wearingGauntlets => Offset(-.34, -1.03 + breath),
    LiteWeapon.arco => Offset(-.21, -1.045 + breath),
    LiteWeapon.carabinaImpulsi => Offset(-.10, -.875 + breath),
    LiteWeapon.falceRunica => Offset(-.44, -.855 + breath),
    _ => figureArt == null && !crossBodyGrip
        ? Offset(farShoulder.dx - .09, -1.02 + breath)
        : Offset(farShoulder.dx - .13, -1.08 + breath),
  };

  // Boots and ink shadow have support under the same feet seen at game scale.
  final cast = Path()
    ..moveTo(-.62, .08)
    ..quadraticBezierTo(-.43, -.15, -.10, -.13)
    ..lineTo(.25, -.12)
    ..lineTo(.70, -.06)
    ..lineTo(.47, .03)
    ..lineTo(.83, .12)
    ..lineTo(.42, .19)
    ..lineTo(.14, .17)
    ..lineTo(-.06, .25)
    ..quadraticBezierTo(-.48, .22, -.62, .08)
    ..close();
  canvas.drawPath(cast, Paint()..color = edge.withValues(alpha: .82));

  if (figureArt != null) {
    _armedFigure(canvas, figureArt, hero, ghost);
  } else {
    if (cloaked || !lean) {
      final hem = cloaked ? -.06 : -.44;
      final cape = Path()
        ..moveTo(-shoulders + .06, neck + .12)
        ..quadraticBezierTo(-.58, -1.29, -.64, -.94)
        ..quadraticBezierTo(-.78 - walkSwing * .84, -.60, -.98, hem - .09)
        ..lineTo(-.70, hem - .16)
        ..lineTo(-.79, hem + .07)
        ..lineTo(-.39, hem - .11)
        ..lineTo(-.48, hem + .02)
        ..quadraticBezierTo(-.21, -.26, .17, -.44)
        ..lineTo(.36, -1.26)
        ..close();
      _brushShape(canvas, cape, fold, edge, .063);
      _poly(canvas, [
        Offset(-shoulders + .075, neck + .18),
        const Offset(-.55, -1.29),
        const Offset(-.68, -.78),
        Offset(-.92 - walkSwing, hem - .15),
        Offset(-.60, hem - .26),
        const Offset(-.40, -.82),
        const Offset(-.29, -1.15),
      ], cloth);
      _poly(canvas, [
        const Offset(-.56, -.92),
        const Offset(-.61, -.71),
        Offset(-.72, hem - .19),
        Offset(-.55, hem - .30),
        const Offset(-.47, -.82),
      ], light.withValues(alpha: .78));
    }
    final stepBack = lean ? -.40 : -.29;
    final stepFront = lean ? .33 : .31;
    final lift = math.cos(cadence) * pace;
    final ankleBack = Offset(
      stepBack - walkSwing,
      (lean ? -.10 : -.06) - math.max(0, -lift) * .10,
    );
    final ankleFront = Offset(stepFront + walkSwing, -math.max(0, lift) * .10);
    _heroBoot(
      canvas,
      Offset(hip - .17, -.67),
      Offset(stepBack + .04, -.36),
      ankleBack,
      Color.lerp(boot, edge, .33)!,
      bootEdge,
      edge,
      lean,
    );
    _heroBoot(
      canvas,
      Offset(hip + .17, -.66),
      Offset(stepFront - .08, -.34),
      ankleFront,
      boot,
      bootEdge,
      edge,
      lean,
    );

    if (!crossBodyGrip) {
      _heroArm(
        canvas,
        farShoulder,
        farElbow,
        support,
        fold,
        trim,
        edge,
        narrow: lean,
      );
    }
    final chest = Path()
      ..moveTo(-shoulders + shift, neck + .11)
      ..quadraticBezierTo(-shoulders - .06, -1.15, -.27, -.79)
      ..lineTo(-.32, -.59)
      ..lineTo(-.15, -.53)
      ..lineTo(hip + .24, -.57)
      ..lineTo(.31, -.81)
      ..lineTo(nearShoulder.dx + .06, neck + .26)
      ..quadraticBezierTo(.28, neck + .06, -.05, neck + .08)
      ..close();
    _brushShape(canvas, chest, cloth, edge, .069);
    _poly(canvas, [
      Offset(nearShoulder.dx + .052, neck + .282),
      const Offset(.20, -.98),
      const Offset(.145, -.82),
      Offset(hip + .23, -.577),
      const Offset(-.12, -.545),
      const Offset(-.01, -.760),
      const Offset(-.28, -.755),
      const Offset(-.15, -.918),
      const Offset(.064, -.994),
    ], fold);
    _poly(canvas, [
      Offset(-shoulders + shift + .02, neck + .183),
      Offset(-.12, neck + .09),
      Offset(.31, neck + .21),
      const Offset(.21, -1.08),
      const Offset(-.19, -1.12),
      const Offset(-.32, -.935),
    ], light);
    if (armored) {
      final cuirass = stateColor(cloth, trim);
      _poly(
        canvas,
        const [
          Offset(-.34, -1.265),
          Offset(-.16, -1.35),
          Offset(.26, -1.31),
          Offset(.36, -1.15),
          Offset(.20, -.835),
          Offset(-.02, -.714),
          Offset(-.235, -.88),
        ],
        cuirass,
        stroke: edge,
        width: .06,
      );
      _poly(canvas, const [
        Offset(-.24, -1.22),
        Offset(.13, -1.266),
        Offset(.02, -1.12),
        Offset(.28, -1.168),
        Offset(.13, -.923),
        Offset(-.058, -.817),
        Offset(-.176, -.937),
        Offset(-.09, -1.094),
      ], fold);
      _lines(
        canvas,
        const [Offset(-.28, -1.25), Offset(-.16, -1.302), Offset(.183, -1.272)],
        trim,
        .033,
      );
      _dryBrush(
        canvas,
        const Offset(-.23, -1.12),
        const Offset(.064, .02),
        const Offset(.13, -.065),
        trim.withValues(alpha: .6),
        4,
      );
    } else {
      final clasp = lean ? const Offset(-.16, -1.23) : const Offset(.09, -1.31);
      final scarf = Path()
        ..moveTo(shift - .17, neck - .03)
        ..quadraticBezierTo(shift - .45, neck + .14, -.67, neck + .33)
        ..lineTo(-.94 + walkSwing * .4, neck + .29)
        ..lineTo(-.79, neck + .46)
        ..lineTo(-1.02 + walkSwing, neck + .58)
        ..lineTo(-.69, neck + .54)
        ..lineTo(-.46, neck + .39)
        ..quadraticBezierTo(-.05, neck + .22, .26, neck + .32)
        ..lineTo(.25, neck + .13)
        ..lineTo(.14, neck - .03)
        ..close();
      _brushShape(canvas, scarf, lean ? light : fold, edge, .06);
      _poly(canvas, [
        Offset(-.87 + walkSwing * .4, neck + .34),
        Offset(-.68, neck + .37),
        Offset(-.41, neck + .25),
        Offset(-.20, neck + .12),
        Offset(-.13, neck + .07),
        Offset(-.24, neck + .28),
        Offset(-.56, neck + .46),
        Offset(-.88, neck + .52),
      ], lean ? cloth : light);
      _oval(canvas, clasp, .149, .142, trim, stroke: edge, strokeWidth: .04);
      _poly(canvas, [
        clasp + const Offset(-.041, .009),
        clasp + const Offset(.009, -.049),
        clasp + const Offset(.05, .018),
        clasp + const Offset(-.013, .049),
      ], fold);
    }
    _poly(
      canvas,
      const [
        Offset(-.28, -.74),
        Offset(.24, -.655),
        Offset(.275, -.567),
        Offset(.12, -.581),
        Offset(-.315, -.642),
      ],
      boot,
      stroke: edge,
      width: .038,
    );
    _poly(
      canvas,
      const [
        Offset(-.065, -.705),
        Offset(.059, -.67),
        Offset(.055, -.584),
        Offset(-.06, -.596),
        Offset(-.097, -.631),
      ],
      trim,
      stroke: edge,
      width: .03,
    );

    _heroHead(
      canvas,
      Offset(shift, crown),
      front,
      lean,
      appearance.hairstyle,
      skin,
      shadeSkin,
      hair,
      hairGlint,
      trim,
      edge,
    );
  }

  if (crossBodyGrip || figureArt != null) {
    _heroArm(
      canvas,
      farShoulder,
      farElbow,
      support,
      fold,
      trim,
      edge,
      narrow: lean,
    );
  }
  if (wearingGauntlets) {
    _paintWornGauntlet(
      canvas,
      gearArt,
      support,
      farElbow,
      trim,
      edge,
      weapon: equipment,
      offHand: true,
    );
  }
  final elbow = switch (weapon) {
    LiteWeapon.carabinaImpulsi => Offset(.24, -.92 + breath),
    LiteWeapon.guanti => Offset(
      nearShoulder.dx + (preparingAttack ? -.11 : .18),
      -.88 - chargedImpact * .23 + breath,
    ),
    LiteWeapon.arco => Offset(
      (nearShoulder.dx + nearGrip.dx) / 2,
      (nearShoulder.dy + nearGrip.dy) / 2 + .035,
    ),
    _ => Offset(
      nearShoulder.dx + .13 + swing * .14,
      (nearShoulder.dy + nearGrip.dy) / 2 + .09,
    ),
  };
  _heroArm(
    canvas,
    nearShoulder,
    elbow,
    nearGrip,
    cloth,
    trim,
    edge,
    narrow: lean,
  );

  if (!holdsEquipment) {
    _heroGrip(
      canvas,
      nearGrip,
      math.atan2(nearGrip.dy - elbow.dy, nearGrip.dx - elbow.dx),
      skin,
      shadeSkin,
      edge,
      gesture: _HandGesture.grip,
    );
    return;
  }

  if (wearingGauntlets) {
    _paintWornGauntlet(
      canvas, gearArt, nearGrip, elbow, trim, edge, weapon: equipment,
    );
    return;
  }

  if (usingStareyesOffHand) {
    _drawInkPart(
      canvas,
      stareyesArt,
      _stareyesSecondaryGrip,
      at: support,
      angle: heading * .48 - 1.34 + swing * .53,
    );
    _heroGrip(
      canvas,
      support,
      -.75,
      skin,
      shadeSkin,
      edge,
      gesture: _HandGesture.grip,
    );
  } else if (weapon == LiteWeapon.spadaScudo) {
    if (equipment != LiteWeapon.spadaScudo || gearArt == null) {
      _heroShield(canvas, support, offAngle, trim, edge);
    } else {
      _drawInkPart(canvas, gearArt, _inkShield, at: support, angle: offAngle);
    }
  } else if (weapon == LiteWeapon.doppieLame) {
    if (gearArt == null) {
      _actor(canvas, support, .84, .84, () {
        canvas.rotate(offAngle);
        _weapon(canvas, weapon, trim, edge);
      });
    } else {
      _drawInkPart(
        canvas,
        gearArt,
        _inkOffDagger,
        at: support,
        angle: offAngle,
      );
    }
  }
  _actor(canvas, nearGrip, 1, 1, () {
    canvas.rotate(angle);
    if (equipment == LiteWeapon.stareyes && !fallen) {
      final art = stareyesArt ?? gearArt;
      if (art != null) {
        _drawInkPart(canvas, art, _stareyesPrimaryGrip);
      } else {
        _paintWeaponItemFallback(canvas, equipment, trim);
      }
    } else if (!throwing) {
      _holdWeapon(canvas, equipment, gearArt, trim, edge);
    }
    if (weapon == LiteWeapon.arco && gearArt != null) {
      _paintBowDraw(canvas, bowDraw, showArrow: !bowRelease);
    }
  });
  _heroGrip(
    canvas,
    nearGrip,
    math.atan2(nearGrip.dy - elbow.dy, nearGrip.dx - elbow.dx),
    skin,
    shadeSkin,
    edge,
    gesture: throwing
        ? _HandGesture.open
        : switch (weapon) {
            LiteWeapon.carabinaImpulsi ||
            LiteWeapon.fucileScostubandito ||
            LiteWeapon.pistolaRicognitore => _HandGesture.trigger,
            _ => _HandGesture.grip,
          },
  );
  if (weapon != LiteWeapon.spadaScudo) {
    _heroGrip(
      canvas,
      support,
      weapon == LiteWeapon.arco ? angle - .18 : angle + .27,
      skin,
      shadeSkin,
      edge,
      gesture: switch (weapon) {
        LiteWeapon.arco => bowRelease ? _HandGesture.open : _HandGesture.pinch,
        LiteWeapon.boomerang ||
        LiteWeapon.chakram ||
        LiteWeapon.scettro => _HandGesture.open,
        _ => _HandGesture.grip,
      },
    );
  }
}

Color stateColor(Color cloth, Color trim) =>
    Color.lerp(cloth, Color.lerp(trim, const Color(0xff8b8585), .37), .54)!;

void _heroBoot(
  Canvas canvas,
  Offset hip,
  Offset knee,
  Offset ankle,
  Color leather,
  Color trim,
  Color ink,
  bool slender,
) {
  final w = slender ? .119 : .145;
  final foot = ankle + Offset(slender ? .21 : .26, -.004);
  final shape = Path()
    ..moveTo(hip.dx - w, hip.dy)
    ..quadraticBezierTo(
      knee.dx - w * 1.18,
      knee.dy - .145,
      knee.dx - w,
      knee.dy,
    )
    ..quadraticBezierTo(
      ankle.dx - w,
      ankle.dy - .13,
      ankle.dx - w,
      ankle.dy + .007,
    )
    ..quadraticBezierTo(
      ankle.dx - .025,
      ankle.dy + .042,
      foot.dx,
      foot.dy + .034,
    )
    ..quadraticBezierTo(
      foot.dx + .06,
      foot.dy - .017,
      foot.dx - .012,
      foot.dy - .061,
    )
    ..lineTo(ankle.dx + w * .57, ankle.dy - .095)
    ..lineTo(knee.dx + w, knee.dy - .005)
    ..quadraticBezierTo(
      knee.dx + w * 1.04,
      knee.dy - .14,
      hip.dx + w,
      hip.dy - .009,
    )
    ..close();
  _brushShape(canvas, shape, leather, ink, .063);
  _poly(canvas, [
    hip + Offset(-w * .43, .028),
    knee + Offset(w * .28, -.068),
    ankle + Offset(w * .27, -.09),
    foot + const Offset(0, -.026),
    ankle + Offset(-w * .54, .018),
    knee + Offset(-w * .58, .019),
  ], Color.lerp(leather, ink, .51)!);
  for (var index = 0; index < 3; index++) {
    final at = Offset.lerp(knee, ankle, .16 + index * .25)!;
    _lines(
      canvas,
      [at - Offset(w * .81, .013), at + Offset(w * .77, .036)],
      ink,
      .049,
    );
    _lines(
      canvas,
      [at - Offset(w * .76, .023), at + Offset(w * .46, .008)],
      trim,
      .032,
    );
    if (index < 2 && !slender) {
      _poly(
        canvas,
        [
          at + const Offset(.042, -.014),
          at + const Offset(.109, -.003),
          at + const Offset(.097, .056),
          at + const Offset(.033, .044),
        ],
        trim,
        stroke: ink,
        width: .019,
      );
    }
  }
  _lines(
    canvas,
    [ankle + Offset(-w * .74, .005), foot + const Offset(-.046, .013)],
    trim,
    .031,
  );
}

void _heroArm(
  Canvas canvas,
  Offset shoulder,
  Offset elbow,
  Offset wrist,
  Color cloth,
  Color trim,
  Color ink, {
  required bool narrow,
}) {
  final w = narrow ? .105 : .139;
  final point = wrist - elbow;
  final along = point.distance > .01
      ? point / point.distance
      : const Offset(1, 0);
  final rim = Offset(-along.dy, along.dx);
  final arm = Path()
    ..moveTo(shoulder.dx - w, shoulder.dy - w * .44)
    ..quadraticBezierTo(
      elbow.dx - w,
      elbow.dy - .12,
      elbow.dx - w * .70,
      elbow.dy,
    )
    ..lineTo(wrist.dx + rim.dx * .082, wrist.dy + rim.dy * .082)
    ..lineTo(wrist.dx - rim.dx * .082, wrist.dy - rim.dy * .082)
    ..lineTo(elbow.dx + w * .78, elbow.dy - w * .35)
    ..quadraticBezierTo(
      shoulder.dx + w * .82,
      shoulder.dy + w * .34,
      shoulder.dx + w * .8,
      shoulder.dy - w * .49,
    )
    ..close();
  _brushShape(canvas, arm, cloth, ink, .055);
  _poly(canvas, [
    shoulder + Offset(-w * .53, -.018),
    elbow + Offset(-w * .45, .031),
    wrist + rim * .046,
    elbow + Offset(w * .57, -.083),
    shoulder + Offset(w * .50, .014),
  ], Color.lerp(cloth, ink, .63)!);
  final cuff = wrist - along * .094;
  _poly(
    canvas,
    [
      cuff + rim * .098,
      cuff - rim * .09,
      wrist - rim * .083,
      wrist + rim * .083,
    ],
    Color.lerp(_bootLeather, trim, .29)!,
    stroke: ink,
    width: .033,
  );
  _lines(canvas, [cuff - rim * .058, cuff + rim * .05], trim, .024);
}

enum _HandGesture { grip, open, pinch, trigger }

void _heroGrip(
  Canvas canvas,
  Offset at,
  double angle,
  Color skin,
  Color shadow,
  Color ink, {
  required _HandGesture gesture,
}) {
  _actor(canvas, at, 1, 1, () {
    canvas.rotate(angle);
    final open = gesture == _HandGesture.open;
    final aiming =
        gesture == _HandGesture.pinch || gesture == _HandGesture.trigger;
    final hand = Path()
      ..moveTo(-.095, -.062)
      ..quadraticBezierTo(-.054, -.073, -.025, -.06)
      ..lineTo(.024, -.097)
      ..quadraticBezierTo(.055, -.108, .066, -.082);
    if (open) {
      hand
        ..lineTo(.042, -.047)
        ..quadraticBezierTo(.21, -.096, .162, -.044)
        ..lineTo(.127, -.026)
        ..quadraticBezierTo(.219, -.051, .187, -.002)
        ..lineTo(.136, .015)
        ..quadraticBezierTo(.203, .004, .172, .042)
        ..lineTo(.117, .055)
        ..quadraticBezierTo(.165, .053, .136, .077);
    } else if (aiming) {
      hand
        ..quadraticBezierTo(.157, -.109, .172, -.052)
        ..quadraticBezierTo(.175, -.023, .134, -.014)
        ..lineTo(.095, -.029)
        ..quadraticBezierTo(.141, .025, .109, .052)
        ..quadraticBezierTo(.117, .077, .083, .081);
    } else {
      hand
        ..quadraticBezierTo(.129, -.092, .139, -.044)
        ..quadraticBezierTo(.155, -.020, .129, .003)
        ..quadraticBezierTo(.141, .032, .112, .046)
        ..quadraticBezierTo(.115, .081, .081, .081);
    }
    hand
      ..quadraticBezierTo(-.001, .105, -.048, .070)
      ..lineTo(-.096, .044)
      ..close();
    _brushShape(canvas, hand, skin, ink, .025);
    _poly(canvas, const [
      Offset(-.089, .021),
      Offset(-.025, .035),
      Offset(.039, .058),
      Offset(.092, .044),
      Offset(.077, .073),
      Offset(.011, .082),
      Offset(-.048, .058),
    ], shadow);
    // Thumb overlaps the handle. Short arcs separate the visible curled fingers.
    final thumb = Path()
      ..moveTo(-.031, -.043)
      ..quadraticBezierTo(.004, -.068, .040, -.077)
      ..quadraticBezierTo(.088, -.070, .068, -.042)
      ..lineTo(.020, -.018)
      ..quadraticBezierTo(-.011, -.012, -.031, -.043)
      ..close();
    _brushShape(canvas, thumb, Color.lerp(skin, _sand, .24)!, shadow, .013);
    if (!open) {
      final creases = Path()
        ..moveTo(.076, -.024)
        ..quadraticBezierTo(.102, -.011, .127, -.010)
        ..moveTo(.064, .010)
        ..quadraticBezierTo(.088, .025, .118, .027)
        ..moveTo(.051, .044)
        ..quadraticBezierTo(.069, .054, .098, .058);
      canvas.drawPath(
        creases,
        Paint()
          ..color = shadow
          ..style = PaintingStyle.stroke
          ..strokeWidth = .013
          ..strokeCap = StrokeCap.round,
      );
    }
  });
}

void _heroHead(
  Canvas canvas,
  Offset at,
  bool front,
  bool lean,
  OculumLiteHair style,
  Color skin,
  Color skinShade,
  Color hair,
  Color hairGlint,
  Color trim,
  Color ink,
) {
  _actor(canvas, at, lean ? .91 : 1.03, lean ? .95 : 1.035, () {
    if (style == OculumLiteHair.tied) {
      _poly(
        canvas,
        const [
          Offset(-.14, .18),
          Offset(-.36, .12),
          Offset(-.45, .33),
          Offset(-.43, .48),
          Offset(-.50, .61),
          Offset(-.32, .56),
          Offset(-.24, .43),
          Offset(-.22, .30),
        ],
        hair,
        stroke: ink,
        width: .056,
      );
      _dryBrush(
        canvas,
        const Offset(-.383, .286),
        const Offset(-.011, .049),
        const Offset(-.025, .146),
        hairGlint,
        4,
      );
    }
    final head = Path()
      ..moveTo(-.285, .247)
      ..quadraticBezierTo(-.29, .115, -.15, .069)
      ..quadraticBezierTo(.036, -.034, .222, .078)
      ..lineTo(.282, .232)
      ..lineTo(.27, .321)
      ..lineTo(.347, .38)
      ..lineTo(.286, .415)
      ..lineTo(.261, .495)
      ..lineTo(.199, .59)
      ..quadraticBezierTo(.005, .605, -.163, .513)
      ..quadraticBezierTo(-.298, .454, -.285, .247)
      ..close();
    _brushShape(canvas, head, front ? skin : hair, ink, .060);
    if (front) {
      _poly(canvas, const [
        Offset(-.248, .24),
        Offset(-.09, .183),
        Offset(-.087, .308),
        Offset(-.145, .406),
        Offset(-.042, .505),
        Offset(.157, .538),
        Offset(.241, .50),
        Offset(.198, .57),
        Offset(.064, .574),
        Offset(-.156, .499),
        Offset(-.252, .392),
      ], skinShade);
      _poly(canvas, const [
        Offset(.216, .25),
        Offset(.278, .30),
        Offset(.259, .336),
        Offset(.309, .387),
        Offset(.24, .401),
        Offset(.211, .370),
      ], skinShade);
      _poly(canvas, const [
        Offset(.027, .262),
        Offset(.184, .262),
        Offset(.227, .284),
        Offset(.149, .341),
        Offset(.049, .332),
        Offset(.015, .302),
      ], ink);
      _poly(canvas, const [
        Offset(.073, .292),
        Offset(.167, .289),
        Offset(.142, .320),
        Offset(.087, .319),
      ], Color.lerp(skin, trim, .58)!);
      _lines(
        canvas,
        const [Offset(.156, .478), Offset(.213, .468), Offset(.248, .473)],
        ink,
        .035,
      );
    }
    final ruined = style == OculumLiteHair.shaggy ? -.071 : -.014;
    final fringe = Path()
      ..moveTo(-.303, .32)
      ..quadraticBezierTo(-.345, .17, -.281, .053)
      ..lineTo(-.195, .022)
      ..lineTo(-.243, ruined + .031)
      ..lineTo(-.104, ruined)
      ..lineTo(.036, ruined + .034)
      ..lineTo(.17, ruined + .003)
      ..lineTo(.265, .055)
      ..lineTo(.318, .17)
      ..lineTo(.29, .286)
      ..lineTo(.221, .194)
      ..lineTo(.091, .274)
      ..lineTo(.113, .182)
      ..lineTo(-.053, .316)
      ..lineTo(-.025, .227)
      ..lineTo(-.219, .372)
      ..lineTo(-.19, .243)
      ..lineTo(-.303, .32)
      ..close();
    _brushShape(canvas, fringe, hair, ink, .052);
    if (style.needsPaintedSilhouette) {
      _paintNewHair(
        canvas,
        const Rect.fromLTWH(-.36, -.03, .69, .64),
        style,
        hair,
        trim,
      );
      return;
    }
    _poly(canvas, [
      const Offset(-.246, .142),
      Offset(-.119, ruined + .047),
      Offset(.115, ruined + .068),
      const Offset(.194, .139),
      const Offset(.018, .12),
      const Offset(-.094, .202),
      const Offset(-.067, .131),
      const Offset(-.235, .231),
    ], hairGlint);
    _dryBrush(
      canvas,
      const Offset(-.145, .081),
      const Offset(.067, .006),
      const Offset(-.073, .099),
      ink,
      5,
      width: .026,
    );
  });
}

void _heroShield(
  Canvas canvas,
  Offset hand,
  double angle,
  Color trim,
  Color ink,
) {
  _actor(canvas, hand, 1, 1, () {
    canvas.rotate(angle);
    const face = Color(0xff58666d);
    final shield = Path()
      ..moveTo(-.294, -.168)
      ..lineTo(-.197, -.276)
      ..lineTo(.154, -.314)
      ..lineTo(.293, -.212)
      ..quadraticBezierTo(.32, .16, .063, .374)
      ..lineTo(-.059, .407)
      ..quadraticBezierTo(-.263, .21, -.294, -.168)
      ..close();
    _brushShape(canvas, shield, face, ink, .065);
    _poly(canvas, const [
      Offset(-.238, -.153),
      Offset(-.157, -.223),
      Offset(.146, -.25),
      Offset(.205, -.172),
      Offset(.078, -.171),
      Offset(-.164, -.106),
    ], Color(0xffa6a1a0));
    _poly(canvas, const [
      Offset(.222, -.125),
      Offset(.218, .052),
      Offset(.118, .252),
      Offset(-.044, .348),
      Offset(-.122, .242),
      Offset(.048, .015),
    ], const Color(0xff333447));
    _oval(
      canvas,
      const Offset(.005, .014),
      .159,
      .149,
      trim,
      stroke: ink,
      strokeWidth: .044,
    );
    _dryBrush(
      canvas,
      const Offset(-.19, -.08),
      const Offset(.015, .057),
      const Offset(.127, .043),
      ink,
      5,
    );
  });
}

bool _heroUsesPostea(LiteHero hero) =>
    hero == LiteHero.dronePostea || hero == LiteHero.ragnoSaldatore;

void _weapon(Canvas canvas, LiteWeapon weapon, Color accent, Color ink) {
  final steel = Color.lerp(accent, const Color(0xffc8c5c0), .71)!;
  final wood = Color.lerp(accent, const Color(0xff743e32), .67)!;
  final glint = Color.lerp(steel, const Color(0xfff2e3c7), .78)!;
  final steelShadow = Color.lerp(steel, const Color(0xff403744), .62)!;
  switch (weapon.moveset) {
    case LiteWeapon.chakram:
      _paintChakramRing(canvas, tilt: .8, spin: -.15);
    case LiteWeapon.boomerang:
      _poly(
        canvas,
        const [
          Offset(-.12, .14),
          Offset(.22, -.26),
          Offset(.34, -.31),
          Offset(.69, -.202),
          Offset(.83, -.102),
          Offset(.48, -.014),
          Offset(.32, .026),
          Offset(.19, .18),
          Offset(.045, .23),
        ],
        wood,
        stroke: ink,
      );
      _lines(
        canvas,
        const [Offset(.02, .11), Offset(.30, -.18), Offset(.66, -.12)],
        accent,
        .039,
      );
      _poly(canvas, const [
        Offset(-.045, .17),
        Offset(.25, -.12),
        Offset(.37, -.164),
        Offset(.65, -.11),
        Offset(.49, -.073),
        Offset(.31, -.043),
        Offset(.16, .15),
        Offset(.04, .21),
      ], const Color(0xff663628));
      _dryBrush(
        canvas,
        const Offset(.19, -.135),
        const Offset(.081, -.018),
        const Offset(.105, .017),
        glint,
        5,
        width: .019,
      );
    case LiteWeapon.spadaScudo:
      _poly(
        canvas,
        const [
          Offset(-.014, -.065),
          Offset(.22, -.112),
          Offset(.35, -.082),
          Offset(.72, -.09),
          Offset(1.06, -.036),
          Offset(.76, .071),
          Offset(.18, .112),
          Offset(.02, .095),
        ],
        steel,
        stroke: ink,
        width: .046,
      );
      _poly(canvas, const [
        Offset(.09, .046),
        Offset(.46, .02),
        Offset(1.02, -.04),
        Offset(.77, .049),
        Offset(.19, .095),
      ], steelShadow);
      _dryBrush(
        canvas,
        const Offset(.29, .006),
        const Offset(.116, -.008),
        const Offset(.116, -.027),
        glint,
        5,
        width: .014,
      );
      _poly(
        canvas,
        const [
          Offset(-.01, -.20),
          Offset(.05, -.25),
          Offset(.114, -.08),
          Offset(.08, .17),
          Offset(.12, .23),
          Offset(.03, .26),
          Offset(-.025, .17),
        ],
        accent,
        stroke: ink,
        width: .041,
      );
    case LiteWeapon.guanti:
      _poly(
        canvas,
        const [
          Offset(-.17, -.14),
          Offset(.04, -.16),
          Offset(.13, -.23),
          Offset(.30, -.206),
          Offset(.46, -.127),
          Offset(.46, .11),
          Offset(.36, .188),
          Offset(.16, .235),
          Offset(-.14, .146),
        ],
        const Color(0xffa6886d),
        stroke: ink,
      );
      _poly(canvas, const [
        Offset(-.12, -.11),
        Offset(.03, -.11),
        Offset(.02, -.08),
        Offset(-.014, .126),
        Offset(-.12, .127),
      ], steelShadow);
      _poly(canvas, const [
        Offset(.085, .102),
        Offset(.433, -.062),
        Offset(.44, .088),
        Offset(.352, .178),
        Offset(.195, .213),
      ], wood);
      for (var i = 0; i < 3; i++) {
        final at = Offset(.39, -.10 + i * .087);
        _poly(
          canvas,
          [
            at + const Offset(-.058, .036),
            at + const Offset(-.024, -.036),
            at + const Offset(.05, -.02),
            at + const Offset(.075, .03),
            at + const Offset(-.03, .051),
          ],
          steel,
          stroke: ink,
          width: .019,
        );
      }
      _dryBrush(
        canvas,
        const Offset(.063, -.10),
        const Offset(.045, -.041),
        const Offset(.047, .154),
        glint,
        4,
        width: .019,
      );
    case LiteWeapon.arco:
      final bow = Path()
        ..moveTo(.03, -.55)
        ..quadraticBezierTo(.48, -.51, .45, -.34)
        ..quadraticBezierTo(.62, -.24, .56, -.032)
        ..quadraticBezierTo(.65, .19, .46, .31)
        ..quadraticBezierTo(.42, .47, .04, .51);
      canvas.drawPath(
        bow,
        Paint()
          ..strokeWidth = .125
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke
          ..color = ink,
      );
      canvas.drawPath(
        bow,
        Paint()
          ..strokeWidth = .068
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke
          ..color = accent,
      );
      _lines(
        canvas,
        const [Offset(.03, -.55), Offset(-.16, -.03), Offset(.04, .51)],
        steel,
        .025,
      );
      _lines(canvas, const [Offset(-.12, -.03), Offset(.76, -.03)], wood, .045);
      _poly(
        canvas,
        const [Offset(.70, -.085), Offset(.89, -.025), Offset(.71, .018)],
        glint,
        stroke: ink,
        width: .021,
      );
      _dryBrush(
        canvas,
        const Offset(.515, -.231),
        const Offset(.014, .064),
        const Offset(.059, .013),
        ink,
        6,
        width: .019,
      );
    case LiteWeapon.scettro:
      _lines(canvas, const [Offset(-.22, .09), Offset(.70, -.17)], ink, .15);
      _lines(canvas, const [Offset(-.22, .09), Offset(.70, -.17)], wood, .073);
      _poly(
        canvas,
        const [
          Offset(.45, -.116),
          Offset(.54, -.30),
          Offset(.65, -.36),
          Offset(.62, -.234),
          Offset(.72, -.111),
          Offset(.83, -.22),
          Offset(.99, -.257),
          Offset(.90, .026),
          Offset(.73, .11),
          Offset(.51, .045),
        ],
        steelShadow,
        stroke: ink,
        width: .038,
      );
      _poly(
        canvas,
        const [
          Offset(.55, -.16),
          Offset(.67, -.39),
          Offset(.91, -.28),
          Offset(.87, -.03),
          Offset(.69, .04),
        ],
        const Color(0xff8269c9),
        stroke: ink,
      );
      _poly(canvas, const [
        Offset(.67, -.33),
        Offset(.86, -.28),
        Offset(.69, -.13),
      ], const Color(0xffdbccf6));
      _dryBrush(
        canvas,
        const Offset(.01, -.034),
        const Offset(.089, -.028),
        const Offset(.024, .071),
        glint,
        6,
        width: .016,
      );
    case LiteWeapon.falceRunica:
      _lines(canvas, const [Offset(-.63, .42), Offset(.67, -.42)], ink, .146);
      _lines(
        canvas,
        const [Offset(-.63, .42), Offset(.67, -.42)],
        steelShadow,
        .078,
      );
      _poly(
        canvas,
        const [
          Offset(.30, -.26),
          Offset(.55, -.59),
          Offset(.87, -.55),
          Offset(1.12, -.43),
          Offset(1.33, -.17),
          Offset(1.36, .17),
          Offset(1.17, -.105),
          Offset(.99, -.20),
          Offset(.78, -.24),
          Offset(.58, -.13),
        ],
        steel,
        stroke: ink,
      );
      _poly(canvas, const [
        Offset(.61, -.53),
        Offset(.86, -.494),
        Offset(1.07, -.393),
        Offset(1.19, -.239),
        Offset(.98, -.307),
        Offset(.73, -.333),
        Offset(.52, -.245),
      ], steelShadow);
      _dryBrush(
        canvas,
        const Offset(.64, -.435),
        const Offset(.09, .025),
        const Offset(.119, .063),
        const Color(0xff74c5c2),
        5,
        width: .029,
      );
      _dryBrush(
        canvas,
        const Offset(-.22, .229),
        const Offset(.075, -.055),
        const Offset(.014, .076),
        glint,
        5,
        width: .016,
      );
    case LiteWeapon.doppieLame:
      _poly(
        canvas,
        const [
          Offset(-.166, -.043),
          Offset(-.04, -.058),
          Offset(.093, -.076),
          Offset(.29, -.130),
          Offset(.51, -.155),
          Offset(.783, -.294),
          Offset(.70, -.065),
          Offset(.53, .078),
          Offset(.182, .105),
          Offset(.03, .075),
          Offset(-.17, .055),
        ],
        steel,
        stroke: ink,
        width: .055,
      );
      _poly(canvas, const [
        Offset(.181, .051),
        Offset(.458, -.02),
        Offset(.707, -.216),
        Offset(.52, .046),
        Offset(.296, .083),
      ], steelShadow);
      _poly(
        canvas,
        const [
          Offset(.044, -.185),
          Offset(.116, -.129),
          Offset(.12, .117),
          Offset(.068, .178),
          Offset(.036, .105),
        ],
        accent,
        stroke: ink,
        width: .031,
      );
      _dryBrush(
        canvas,
        const Offset(.229, .023),
        const Offset(.078, -.025),
        const Offset(.118, -.052),
        glint,
        4,
        width: .02,
      );
    case LiteWeapon.carabinaImpulsi:
      _poly(
        canvas,
        const [
          Offset(-.44, -.063),
          Offset(-.27, -.173),
          Offset(.16, -.17),
          Offset(.26, -.267),
          Offset(.65, -.239),
          Offset(.72, -.126),
          Offset(1.07, -.09),
          Offset(1.12, .048),
          Offset(.73, .084),
          Offset(.48, .127),
          Offset(.385, .259),
          Offset(.20, .208),
          Offset(.22, .092),
          Offset(-.26, .102),
        ],
        steelShadow,
        stroke: ink,
        width: .057,
      );
      _poly(canvas, const [
        Offset(.214, -.168),
        Offset(.331, -.248),
        Offset(.614, -.208),
        Offset(.66, -.158),
        Offset(.469, -.082),
        Offset(.267, -.088),
      ], steel);
      _lines(
        canvas,
        const [
          Offset(-.24, -.057),
          Offset(.235, -.047),
          Offset(.438, .017),
          Offset(.687, -.035),
          Offset(1.018, -.025),
        ],
        const Color(0xff80d7ce),
        .027,
      );
      _dryBrush(
        canvas,
        const Offset(.39, -.10),
        const Offset(.079, -.01),
        const Offset(-.015, .14),
        glint,
        4,
        width: .025,
      );
    case LiteWeapon.piccaOssidiana || LiteWeapon.balestraRunica:
      _paintBossWeaponItem(canvas, weapon);
    case LiteWeapon.fucileScostubandito:
      _poly(
        canvas,
        const [
          Offset(-.58, .02),
          Offset(-.39, -.13),
          Offset(.29, -.10),
          Offset(.55, -.045),
          Offset(.43, .10),
          Offset(.12, .17),
          Offset(.04, .10),
          Offset(-.48, .19),
        ],
        const Color(0xff875737),
        stroke: ink,
        width: .065,
      );
      _lines(canvas, const [Offset(-.08, -.12), Offset(1.21, -.12)], ink, .15);
      _lines(
        canvas,
        const [Offset(.01, -.13), Offset(1.19, -.13)],
        const Color(0xffc79055),
        .085,
      );
      _lines(
        canvas,
        const [Offset(.11, -.159), Offset(1.13, -.159)],
        const Color(0xfff4cb86),
        .025,
      );
    default:
      break;
  }
}

void _paintArchonWarning(Canvas canvas, LiteRun run, LiteEnemy boss) {
  final attack = boss.archonAttack;
  final target = boss.attackTarget;
  if (attack == null || target == null) return;
  final progress = (1 - boss.windup / attack.windup).clamp(0.0, 1.0);
  final earth = Color.lerp(
    const Color(0xffc96255),
    const Color(0xffffd188),
    progress,
  )!;
  final fill = Paint()..color = earth.withValues(alpha: .13 + progress * .17);
  final rim = Paint()
    ..color = earth
    ..strokeWidth = .055 + progress * .045
    ..style = PaintingStyle.stroke;
  final origin = _offset(boss.position);
  switch (attack) {
    case LiteArchonAttack.impact:
      final center = _offset(target);
      canvas.drawCircle(center, attack.radius, fill);
      canvas.drawCircle(center, attack.radius, rim);
      final split = Path()
        ..moveTo(center.dx - attack.radius * .9, center.dy + .4)
        ..relativeLineTo(attack.radius * .65, -.62)
        ..relativeLineTo(.7, .42)
        ..relativeLineTo(attack.radius * .85, -.5);
      canvas.drawPath(split, rim);
    case LiteArchonAttack.fault:
      if (run.archonFault(boss) case (final start, final end)) {
        final from = _offset(start);
        final to = _offset(end);
        final direction = to - from;
        if (direction.distance <= .001) return;
        final wing =
            Offset(-direction.dy, direction.dx) *
            (attack.radius / direction.distance);
        final strip = Path()
          ..addPolygon([from + wing, to + wing, to - wing, from - wing], true);
        canvas.drawPath(strip, fill);
        canvas.drawPath(strip, rim);
        canvas.drawLine(from, to, rim);
      }
    case LiteArchonAttack.crown:
      for (final direction in run.archonCrownDirections(boss)) {
        final ray = _offset(direction);
        final shard = origin + ray * (1.80 + progress * .45);
        final wing = Offset(-ray.dy, ray.dx) * .17;
        final chip = Path()
          ..addPolygon([
            shard + ray * .28,
            shard + wing,
            shard - ray * .14,
            shard - wing,
          ], true);
        canvas.drawPath(chip, fill);
        canvas.drawPath(chip, rim);
        canvas.drawLine(origin + ray * 2.4, origin + ray * 4.7, rim);
      }
  }
}

void _paintArchon(Canvas canvas, ui.Image art, LiteEnemy boss, double time) {
  final warning = boss.chamberWarning;
  final windup = boss.archonAttack?.windup ?? 1;
  final charge = warning != null
      ? (1 - warning.remaining / 1.11).clamp(0.0, 1.0)
      : boss.attacking
      ? (1 - boss.windup / windup).clamp(0.0, 1.0)
      : 0.0;
  final strike = (boss.strikePose / .24).clamp(0.0, 1.0);
  final flash = (boss.hitFlash * 2).clamp(0.0, .22);
  final (gather, pitch, step) = switch (boss.attacking
      ? boss.archonAttack
      : null) {
    LiteArchonAttack.impact => (.105, .12, .20),
    LiteArchonAttack.fault => (.035, .16, .31),
    LiteArchonAttack.crown => (-.062, -.08, .08),
    null => switch (warning?.pattern) {
      LiteChamberPattern.ventaglio => (.028, .105, .16),
      LiteChamberPattern.fenditura => (.082, .15, .18),
      LiteChamberPattern.corona => (-.055, -.08, .08),
      LiteChamberPattern.croce || LiteChamberPattern.morsa => (.058, .095, .11),
      null => (.0, .06, .11),
    },
  };
  final weight = charge * charge;
  final idle = (.010 + boss.stride.strength * .018) * math.sin(time * 5.1);
  final h = 3.05 * (1 + idle - weight * gather - strike * .047);
  final w = 3.05 * art.width / art.height * (1 + weight * gather * .62);
  if (boss.hp <= 0) {
    canvas.rotate(1.16);
  } else {
    canvas.translate(-strike * step, -idle * .42);
    canvas.rotate(pitch * (weight - strike * .42));
  }
  canvas.scale(-1, 1);
  final spritePaint = Paint()..filterQuality = FilterQuality.low;
  if (flash > 0 || boss.archonPhase > 1 || boss.exalted) {
    final tint = boss.exalted
        ? const Color(0xfff09579)
        : const Color(0xffed9862);
    spritePaint.colorFilter = ColorFilter.mode(
      tint.withValues(
        alpha:
            flash +
            (boss.archonPhase - 1) * .055 +
            (boss.exalted ? .025 + weight * .07 : 0),
      ),
      BlendMode.srcATop,
    );
  }
  canvas.drawImageRect(
    art,
    Rect.fromLTWH(0, 0, art.width.toDouble(), art.height.toDouble()),
    Rect.fromLTWH(-w / 2, -h, w, h),
    spritePaint,
  );
}

void _paintScientistMending(Canvas canvas, Offset ground, double remaining) {
  const jade = Color(0xff75c2a2);
  const gold = Color(0xffd6c194);
  final progress = (1 - remaining / LitePosteaScientist.healWindup).clamp(0.0, 1.0);
  final radius = 1.48 - progress * .33;
  _oval(canvas, ground, radius, radius * .66,
      jade.withValues(alpha: .14), stroke: jade, strokeWidth: .045);
  for (var i = 0; i < 8; i++) {
    final angle = i * math.pi / 4 + .18;
    final spoke = Offset(math.cos(angle), math.sin(angle) * .66);
    final point = ground + spoke * radius;
    _inkSlash(canvas, point, point - spoke * .25, jade, .049);
    final age = (progress + i / 8) % 1;
    final mote = ground + spoke * (.68 + .28 * age) - Offset(0, 1.5 * age);
    _inkSlash(canvas, mote, mote + const Offset(.09, -.22),
        gold.withValues(alpha: .89 * (1 - age)), .055);
  }
}

void _paintScientistWarning(
  Canvas canvas,
  LitePosteaScientistCue cue,
  double remaining,
) {
  const alert = Color(0xffe6a56c);
  final at = _offset(cue.mark);
  final progress = (1 - remaining / cue.attack.windup).clamp(0.0, 1.0);
  final shaded = Paint()..color = alert.withValues(alpha: .13 + progress * .12);
  if (cue.attack == LitePosteaScientistAttack.pugno) {
    final origin = _offset(cue.origin);
    final delta = at - origin;
    final heading = math.atan2(delta.dy, delta.dx);
    final half = math.acos(.72);
    canvas.drawArc(Rect.fromCircle(center: origin, radius: cue.attack.reach),
      heading - half, 2 * half, true, shaded);
    return;
  }

  final rubble = cue.attack == LitePosteaScientistAttack.macerie;
  final radius = rubble ? LitePosteaScientist.rubbleRadius : LitePosteaScientist.slamRadius;
  canvas.drawCircle(at, radius, shaded);
  canvas.drawCircle(at, radius, Paint()
    ..color = alert
    ..strokeWidth = .052
    ..style = PaintingStyle.stroke);
  for (var index = 0; index < 5; index++) {
    final angle = math.pi * index * .4 + .44;
    final direction = Offset(math.cos(angle), math.sin(angle));
    _inkSlash(canvas, at + direction * radius * .23,
      at + direction * radius * .82, alert.withValues(alpha: .52), .036);
    if (rubble && progress > .33) {
      final local = (progress - .33) / .67;
      final ground = at + direction * radius * .63;
      _oval(canvas, ground, .18, .085, const Color(0x951d181f));
      final piece = ground - Offset(0, (1 - local * local) * (1.7 + index * .17));
      _poly(canvas, [piece - const Offset(.095, .09), piece + const Offset(.09, -.055),
        piece + const Offset(.065, .10), piece - const Offset(.1, -.065)],
        const Color(0xff6c6570), stroke: _ink, width: .035);
    }
  }
}

void _paintScientistImpact(Canvas canvas, Offset at, double radius, double age) {
  final progress = (age / .44).clamp(0.0, 1.0);
  if (progress >= 1) return;
  const dust = Color(0xffd5a187);
  canvas.drawCircle(at, radius * (.52 + progress * .48), Paint()
    ..color = dust.withValues(alpha: .70 * (1 - progress))
    ..strokeWidth = .16 * (1 - progress)
    ..style = PaintingStyle.stroke);
  for (var index = 0; index < 7; index++) {
    final angle = math.pi * index * 2 / 7 + .25;
    final direction = Offset(math.cos(angle), math.sin(angle));
    final mote = at + direction * radius * (.28 + progress * .54) - Offset(0, progress * .34);
    _oval(canvas, mote, .21 - progress * .12, .13,
      dust.withValues(alpha: .54 * (1 - progress)));
  }
}

// The existing technical silhouettes have no front or back cels.
void _paintPosteaPrototypeFacing(
  Canvas canvas,
  Offset at,
  double size,
  LitePosteaBossFacing facing,
) {
  final forward = _offset(facing.direction);
  final side = Offset(-forward.dy, forward.dx);
  final tip = at + forward * (size * .80);
  final base = at + forward * (size * .58);
  _lines(canvas, [
    base + side * (size * .14),
    tip,
    base - side * (size * .14),
  ], const Color(0xffbe996d), .037);
}

// Fallback for an unavailable Scientist atlas.
void _paintScientistPrototype(Canvas canvas, LiteEnemy actor, double time) {
  const coat = Color(0xff6c7289);
  const undershirt = Color(0xff34394b);
  const skin = Color(0xffa98778);
  const glass = Color(0xffae769e);
  final posture = actor.scientistCue?.attack;
  final crouch = posture == LitePosteaScientistAttack.schianto && actor.scientistLeapHeight == 0 ? .14 : 0.0;
  final arm = posture == LitePosteaScientistAttack.pugno ? .32 : 0.0;
  _inkSlash(canvas, const Offset(-.30, -.92), const Offset(-.46, -.09), undershirt, .33);
  _inkSlash(canvas, const Offset(.30, -.91), const Offset(.41, -.09), undershirt, .36);
  _lines(canvas, const [Offset(-.57, -.055), Offset(-.28, -.055)], _ink, .115);
  _lines(canvas, const [Offset(.29, -.055), Offset(.58, -.055)], _ink, .115);
  canvas.save();
  canvas.translate(0, crouch);
  _poly(canvas, const [Offset(-.76, -1.60), Offset(-.45, -1.96),
    Offset(.50, -1.96), Offset(.74, -1.61), Offset(.37, -.76), Offset(-.36, -.76)],
    coat, stroke: _ink, width: .072);
  _poly(canvas, const [Offset(-.19, -1.87), Offset(.27, -1.83),
    Offset(.31, -.81), Offset(-.04, -.77)], undershirt);
  _inkSlash(canvas, const Offset(-.57, -1.58), const Offset(-.71, -.92), skin, .34);
  final fist = Offset(.73 + arm, -.89 - arm);
  _inkSlash(canvas, const Offset(.54, -1.58), fist, skin, .38);
  _oval(canvas, fist, .34, .27, skin, stroke: _ink, strokeWidth: .049);
  _oval(canvas, const Offset(.15, -1.96), .62, .60, skin, stroke: _ink, strokeWidth: .045);
  _poly(canvas, const [Offset(-.11, -2.02), Offset(.03, -1.95),
    Offset(.41, -1.97), Offset(.25, -1.69), Offset(.10, -1.79)],
    const Color(0xffd4ccc4), stroke: _ink, width: .028);
  _inkSlash(canvas, const Offset(.10, -2.09), const Offset(.38, -2.09), glass, .09);
  _oval(canvas, const Offset(.11, -1.43), .19, .23,
    glass.withValues(alpha: .79 + .18 * math.sin(time * 10)));
  canvas.restore();
}

void _paintMegaPolloMechanics(
  Canvas canvas,
  LiteRun run,
  LiteEnemy boss,
  Rect visible,
  bool Function(math.Point<double>) masked,
) {
  for (final fragment in run.megaPolloFragments(boss)) {
    final at = _offset(fragment.ground);
    if (!visible.contains(at) || masked(fragment.ground)) continue;
    if (fragment.height == 0 && run.usesSuspendedFloor &&
        !run.suspendedPlatforms.any((platform) => platform.contains(fragment.ground))) {
      continue;
    }
    _shadow(canvas, at, .13, .065, alpha: .45);
    canvas.save();
    canvas.translate(at.dx, at.dy - fragment.height);
    canvas.rotate(fragment.rotation);
    _poly(canvas, const [Offset(-.13, .03), Offset(.03, -.09),
      Offset(.14, .01), Offset(.005, .07)], const Color(0xff99735d),
      stroke: _ink, width: .025);
    canvas.restore();
  }
  final cue = boss.megaPolloCue;
  final target = boss.attackTarget;
  if (cue == null || target == null || masked(target) ||
      !(visible.contains(_offset(boss.position)) || visible.contains(_offset(target)))) {
    return;
  }
  const warning = Color(0xfff0a763);
  final origin = _offset(boss.position);
  switch (cue.attack) {
    case LiteMegaPolloAttack.raffica:
      for (final direction in run.megaPolloSpread(boss, cue)) {
        _inkSlash(canvas, origin, origin + _offset(direction) * 6.3,
          warning.withValues(alpha: .44), .044);
      }
    case LiteMegaPolloAttack.segugio:
      const tracking = Color(0xff6cedd3);
      for (final direction in run.megaPolloSpread(boss, cue)) {
        _inkSlash(
          canvas,
          origin,
          origin + _offset(direction) * 5.2,
          tracking.withValues(alpha: .64),
          .048,
        );
      }
      for (var wave = 1; wave <= LiteMegaPolloCue.segugioWaves; wave++) {
        canvas.drawCircle(
          origin + Offset((wave - 2) * .32, -2.95),
          .10,
          Paint()..color = wave == cue.segugioWave
              ? tracking
              : tracking.withValues(alpha: .26),
        );
      }
    case LiteMegaPolloAttack.uova:
      for (final mark in cue.eggMarks) {
        if (visible.contains(_offset(mark)) && !masked(mark)) {
          _paintMegaPolloEggWarning(canvas, _offset(mark), warning);
        }
      }
    case LiteMegaPolloAttack.carica:
      final (start, end) = run.megaPolloChargeLane(boss, cue);
      if (start == end) return;
      final from = _offset(start);
      final to = _offset(end);
      final tangent = (to - from) / (to - from).distance;
      final side = Offset(-tangent.dy, tangent.dx) * cue.width;
      _poly(canvas, [from - side, to - side, to + side, from + side],
        warning.withValues(alpha: .20), stroke: warning, width: .045);
    case LiteMegaPolloAttack.schianto:
      final at = _offset(target);
      canvas.drawCircle(at, cue.blastRadius, Paint()..color = warning.withValues(alpha: .18));
      canvas.drawCircle(at, cue.blastRadius, Paint()
        ..color = warning
        ..strokeWidth = .047
        ..style = PaintingStyle.stroke);
  }
}

void _paintMegaPolloEggWarning(
  Canvas canvas,
  Offset mark,
  Color color, {
  double urgency = 0,
}) {
  const radius = LiteMegaPolloCombat.eggRadius;
  canvas.drawCircle(
    mark,
    radius,
    Paint()..color = color.withValues(alpha: .14 + .20 * urgency),
  );
  canvas.drawCircle(
    mark,
    radius,
    Paint()
      ..color = color
      ..strokeWidth = .045 + .04 * urgency
      ..style = PaintingStyle.stroke,
  );
}

const _inkAtlasCell = 256.0;
const _inkAtlasColumns = 4;
const _inkAtlasRows = 2;
const _inkAtlasFeet = Offset(128, 249);

ui.Image? _eightCelInkAtlas(ui.Image? art) {
  if (art?.width != _inkAtlasCell * _inkAtlasColumns ||
      art?.height != _inkAtlasCell * _inkAtlasRows) {
    return null;
  }
  return art;
}

void _paintEightCelInk(
  Canvas canvas,
  ui.Image atlas,
  int cell,
  double size, {
  double? groundPivot,
}) {
  final source = Rect.fromLTWH(
    (cell % _inkAtlasColumns) * _inkAtlasCell,
    (cell ~/ _inkAtlasColumns) * _inkAtlasCell,
    _inkAtlasCell,
    _inkAtlasCell,
  );
  final scale = size / _inkAtlasCell;
  final destination = Rect.fromLTWH(
    -_inkAtlasFeet.dx * scale,
    -(groundPivot ?? _inkAtlasFeet.dy) * scale,
    size,
    size,
  );
  canvas.drawImageRect(atlas, source, destination, _inkGearSampler);
}

void _paintMegaPolloInk(Canvas canvas, ui.Image atlas, LiteEnemy boss) {
  final cue = boss.megaPolloCue;
  final brace = cue == null
      ? 0.0
      : 1 - (boss.windup / cue.currentWindup).clamp(0.0, 1.0);
  final recoil = (boss.strikePose / .24).clamp(0.0, 1.0);
  final step = math.sin(boss.stride.distance * 3.6) * boss.stride.strength;
  // The atlas pivot remains on the ground through steps, windup and release.
  canvas.save();
  canvas.scale(
    1 + .035 * brace + .015 * step,
    1 - .050 * brace + .044 * recoil + .018 * step,
  );
  _paintEightCelInk(
    canvas,
    atlas,
    boss.poseFacing.index,
    2.45,
  );
  canvas.restore();
}

void _paintScientistInk(Canvas canvas, ui.Image atlas, LiteEnemy boss) {
  final cue = boss.scientistCue;
  final brace = cue == null || boss.scientistLeapHeight > 0
      ? 0.0
      : 1 - (boss.windup / cue.attack.windup).clamp(0.0, 1.0);
  final recovery = (boss.strikePose / .24).clamp(0.0, 1.0);
  final mend = boss.scientistHealRemaining <= 0 ? 0.0 :
      math.sin(math.pi * (1 - boss.scientistHealRemaining / LitePosteaScientist.healWindup));
  canvas.save();
  canvas.scale(
    1 + .045 * brace - .024 * recovery + .036 * mend,
    1 - .085 * brace + .035 * recovery - .047 * mend,
  );
  _paintEightCelInk(
    canvas,
    atlas,
    boss.poseFacing.index,
    2.45,
  );
  canvas.restore();
}

// The technical silhouette is a temporary fallback until an atlas decodes.
void _paintMegaPolloPrototype(Canvas canvas, LiteEnemy boss, double time) {
  final broken = boss.megaPolloPhase == 2;
  const copper = Color(0xff99735d);
  const steel = Color(0xff494953);
  const light = Color(0xff6ab5ba);
  final body = const Offset(-.08, -1.02);
  _inkSlash(canvas, const Offset(-.43, -.73), const Offset(-.49, -.09), steel, .20);
  _inkSlash(canvas, const Offset(.18, -.65), const Offset(.23, -.09), copper, .19);
  _lines(canvas, const [Offset(-.56, -.055), Offset(-.29, -.045)], copper, .10);
  _lines(canvas, const [Offset(.14, -.055), Offset(.45, -.045)], copper, .10);
  _poly(canvas, const [Offset(-.55, -1.14), Offset(-.95, -1.52),
    Offset(-.84, -1.05), Offset(-.48, -.82)], steel, stroke: _ink);
  _oval(canvas, body, 1.37, .82, steel, stroke: _ink, strokeWidth: .073);
  if (broken) {
    _oval(canvas, body, .60, .51, const Color(0xff242832), stroke: copper);
    final pulse = .76 + .2 * math.sin(time * 17);
    _oval(canvas, body, .26, .24, light.withValues(alpha: pulse));
    _inkSlash(canvas, body + const Offset(.19, -.10),
      body + Offset(.51, -.51 - pulse * .18), const Color(0xffffc786), .046);
  } else {
    _poly(canvas, const [Offset(-.58, -1.20), Offset(.39, -1.30),
      Offset(.29, -.88), Offset(-.37, -.72)], copper, stroke: _ink, width: .049);
    _inkSlash(canvas, const Offset(-.36, -.99), const Offset(.18, -1.07), light, .038);
  }
  _inkSlash(canvas, const Offset(.38, -1.14), const Offset(.56, -1.78), steel, .34);
  _oval(canvas, const Offset(.58, -1.82), .56, .48, copper, stroke: _ink);
  _poly(canvas, const [Offset(.80, -1.89), Offset(1.09, -1.84),
    Offset(.79, -1.70)], const Color(0xffc28e63), stroke: _ink, width: .034);
  _oval(canvas, const Offset(.67, -1.88), .105, .078, light);
}

double _enemyScale(LiteEnemyKind kind) => switch (kind) {
  LiteEnemyKind.scostubandito => .83,
  LiteEnemyKind.granScostumato => 1.54,
  LiteEnemyKind.babyForestDemon => .70,
  LiteEnemyKind.forestDemon => 1.50,
  LiteEnemyKind.slime => .92,
  LiteEnemyKind.costrutto => 1.04,
  LiteEnemyKind.ragnoSaldatore => .9,
  LiteEnemyKind.miruscyrus => 1.40,
  LiteEnemyKind.dronePostea => .86,
  LiteEnemyKind.luce || LiteEnemyKind.ombra => 1.23,
  LiteEnemyKind.veyrth => 1.48,
  LiteEnemyKind.arconte => 1.50,
  LiteEnemyKind.minionVeyrth || LiteEnemyKind.ecoSpeculare => .76,
  LiteEnemyKind.rasvyr => 1.12,
  LiteEnemyKind.orbryx => .95,
  LiteEnemyKind.lupoLunare => 1.06,
  LiteEnemyKind.gablyn || LiteEnemyKind.guardiaLunare => .92,
  LiteEnemyKind.guardianoLunare => 1.35,
  LiteEnemyKind.goblinColtello ||
  LiteEnemyKind.goblinColla ||
  LiteEnemyKind.goblinFango => .76,
  LiteEnemyKind.reGoblin => 1.33,
  LiteEnemyKind.pollo ||
  LiteEnemyKind.raganella ||
  LiteEnemyKind.pipistrello => .85,
  LiteEnemyKind.guardiaSolare || LiteEnemyKind.eliteLunare => .95,
  LiteEnemyKind.eliteSolare || LiteEnemyKind.aberrazioneSolare => 1.12,
  LiteEnemyKind.guardianoSolare || LiteEnemyKind.custodeLunare => 1.34,
  LiteEnemyKind.demoneMinore => .81,
  LiteEnemyKind.demoneIntermedio || LiteEnemyKind.demoneMaggiore => 1.12,
  LiteEnemyKind.diavolo => 1.40,
  LiteEnemyKind.divoramitu => 2.46,
  LiteEnemyKind.cuccioloDivoramitu => .72,
  LiteEnemyKind.divoramituBoss => 2.68,
  LiteEnemyKind.funerys ||
  LiteEnemyKind.sacrycrab ||
  LiteEnemyKind.lapysrieth => .93,
  LiteEnemyKind.vegliante ||
  LiteEnemyKind.gelycryn ||
  LiteEnemyKind.nymboryth => 1.18,
  LiteEnemyKind.vesanybel ||
  LiteEnemyKind.thalvyr ||
  LiteEnemyKind.aerovyr => 1.48,
  LiteEnemyKind.baghest => 1.40,
  LiteEnemyKind.corrottoRosso => .98,
  LiteEnemyKind.bunnys => .84,
  LiteEnemyKind.solrel => .90,
  LiteEnemyKind.moscaCampana => .78,
  LiteEnemyKind.armadilloCorazzato => .88,
  LiteEnemyKind.pustryth => 1.49,
  LiteEnemyKind.golemCarne => 1.42,
  LiteEnemyKind.rondineGuglie => 1.12,
  LiteEnemyKind.gambio => .88,
  LiteEnemyKind.fayrek => 1.57,
  LiteEnemyKind.mudBoar => .95,
  LiteEnemyKind.bipedMudBoar => 1.11,
  LiteEnemyKind.patalpa => .95,
  LiteEnemyKind.megaPolloBionico => 1.45,
  LiteEnemyKind.guardiaMinorePostea => .98,
  LiteEnemyKind.guardiaElitePostea => 1.14,
  LiteEnemyKind.scienziatoPazzo => 1.66,
};

double _enemyHeight(LiteEnemyKind kind) => switch (kind) {
  LiteEnemyKind.scostubandito => 1.77,
  LiteEnemyKind.granScostumato => 2.12,
  LiteEnemyKind.forestDemon || LiteEnemyKind.babyForestDemon => 1.82,
  LiteEnemyKind.slime => .81,
  LiteEnemyKind.costrutto => 1.52,
  LiteEnemyKind.ragnoSaldatore => 1.35,
  LiteEnemyKind.miruscyrus => 2.19,
  LiteEnemyKind.dronePostea => 1.15,
  LiteEnemyKind.luce ||
  LiteEnemyKind.ombra ||
  LiteEnemyKind.ecoSpeculare => 2.23,
  LiteEnemyKind.veyrth => 2.44,
  LiteEnemyKind.arconte => 3.05,
  LiteEnemyKind.minionVeyrth => 1.49,
  LiteEnemyKind.rasvyr => 1.94,
  LiteEnemyKind.orbryx => 1.67,
  LiteEnemyKind.lupoLunare => 1.69,
  LiteEnemyKind.gablyn => 1.47,
  LiteEnemyKind.guardiaLunare => 2.12,
  LiteEnemyKind.guardianoLunare => 2.85,
  LiteEnemyKind.goblinColtello ||
  LiteEnemyKind.goblinColla ||
  LiteEnemyKind.goblinFango => 1.97,
  LiteEnemyKind.reGoblin => 2.40,
  LiteEnemyKind.pollo ||
  LiteEnemyKind.raganella ||
  LiteEnemyKind.pipistrello => 1.30,
  LiteEnemyKind.guardiaSolare || LiteEnemyKind.eliteLunare => 2.20,
  LiteEnemyKind.eliteSolare || LiteEnemyKind.aberrazioneSolare => 2.47,
  LiteEnemyKind.guardianoSolare || LiteEnemyKind.custodeLunare => 2.94,
  LiteEnemyKind.demoneMinore => 1.78,
  LiteEnemyKind.demoneIntermedio || LiteEnemyKind.demoneMaggiore => 2.47,
  LiteEnemyKind.diavolo => 2.95,
  LiteEnemyKind.bunnys => 2.39,
  LiteEnemyKind.solrel => 2.07,
  LiteEnemyKind.moscaCampana => 2.18,
  LiteEnemyKind.armadilloCorazzato => 1.30,
  LiteEnemyKind.pustryth => 1.89,
  LiteEnemyKind.golemCarne => 2.19,
  LiteEnemyKind.rondineGuglie => 1.95,
  LiteEnemyKind.gambio => 1.04,
  LiteEnemyKind.fayrek => 2.87,
  LiteEnemyKind.mudBoar => 1.52,
  LiteEnemyKind.bipedMudBoar => 2.13,
  LiteEnemyKind.patalpa => 1.63,
  LiteEnemyKind.megaPolloBionico => 2.25,
  LiteEnemyKind.guardiaMinorePostea => 1.87,
  LiteEnemyKind.guardiaElitePostea => 2.05,
  LiteEnemyKind.scienziatoPazzo => 2.25,
  LiteEnemyKind.divoramitu || LiteEnemyKind.divoramituBoss => 2.25,
  LiteEnemyKind.cuccioloDivoramitu => 1.6,
  LiteEnemyKind.funerys => 1.30,
  LiteEnemyKind.vegliante => 2.04,
  LiteEnemyKind.sacrycrab || LiteEnemyKind.gelycryn => 1.53,
  LiteEnemyKind.lapysrieth || LiteEnemyKind.nymboryth => 1.74,
  LiteEnemyKind.vesanybel || LiteEnemyKind.aerovyr => 2.62,
  LiteEnemyKind.thalvyr => 2.14,
  LiteEnemyKind.baghest => 3.15,
  LiteEnemyKind.corrottoRosso => 1.92,
};

void _enemy(
  Canvas canvas,
  LiteEnemyKind kind, {
  required bool fallen,
  required double time,
  required bool cannonRaised,
  double shovelTilt = 0,
}) {
  if (fallen) {
    canvas.translate(-.10, -.08);
    canvas.rotate(1.33);
    canvas.scale(.64);
  }
  final step = fallen ? 0.0 : math.sin(time * 6.0) * .048;
  switch (kind) {
    case LiteEnemyKind.patalpa:
      _patalpaFigure(canvas, step, shovelTilt);
    case LiteEnemyKind.megaPolloBionico || LiteEnemyKind.scienziatoPazzo:
      return;
    case LiteEnemyKind.guardiaMinorePostea || LiteEnemyKind.guardiaElitePostea:
      _construct(canvas, step);
    case LiteEnemyKind.golemCarne ||
        LiteEnemyKind.fayrek ||
        LiteEnemyKind.mudBoar ||
        LiteEnemyKind.bipedMudBoar ||
        LiteEnemyKind.rondineGuglie ||
        LiteEnemyKind.gambio ||
        LiteEnemyKind.bunnys ||
        LiteEnemyKind.solrel ||
        LiteEnemyKind.pustryth ||
        LiteEnemyKind.moscaCampana ||
        LiteEnemyKind.armadilloCorazzato:
      return;
    case LiteEnemyKind.goblinColtello ||
        LiteEnemyKind.goblinFango ||
        LiteEnemyKind.goblinColla ||
        LiteEnemyKind.reGoblin:
      _bandit(
        canvas,
        kind == LiteEnemyKind.reGoblin,
        step,
        cannonRaised: false,
        showFirearm: false,
      );
    case LiteEnemyKind.baghest:
      _forestDemon(canvas, false, step);
    case LiteEnemyKind.corrottoRosso:
      canvas.saveLayer(
        null,
        Paint()
          ..colorFilter = const ColorFilter.mode(
            Color(0xff712232),
            BlendMode.modulate,
          ),
      );
      _forestDemon(canvas, true, step);
      canvas.restore();
    case LiteEnemyKind.scostubandito:
    case LiteEnemyKind.granScostumato:
      _bandit(
        canvas,
        kind == LiteEnemyKind.granScostumato,
        step,
        cannonRaised: !fallen && cannonRaised,
      );
    case LiteEnemyKind.rasvyr ||
        LiteEnemyKind.lupoLunare ||
        LiteEnemyKind.gablyn:
      _forestDemon(canvas, true, step);
    case LiteEnemyKind.orbryx ||
        LiteEnemyKind.pollo ||
        LiteEnemyKind.raganella ||
        LiteEnemyKind.pipistrello:
      _slime(canvas, step);
    case LiteEnemyKind.babyForestDemon:
    case LiteEnemyKind.forestDemon:
      _forestDemon(canvas, kind == LiteEnemyKind.babyForestDemon, step);
    case LiteEnemyKind.slime:
      _slime(canvas, step);
    case LiteEnemyKind.costrutto ||
        LiteEnemyKind.arconte ||
        LiteEnemyKind.guardiaSolare ||
        LiteEnemyKind.eliteSolare ||
        LiteEnemyKind.guardianoSolare ||
        LiteEnemyKind.aberrazioneSolare ||
        LiteEnemyKind.eliteLunare ||
        LiteEnemyKind.custodeLunare ||
        LiteEnemyKind.demoneMinore ||
        LiteEnemyKind.demoneIntermedio ||
        LiteEnemyKind.demoneMaggiore ||
        LiteEnemyKind.diavolo ||
        LiteEnemyKind.divoramitu ||
        LiteEnemyKind.cuccioloDivoramitu ||
        LiteEnemyKind.divoramituBoss ||
        LiteEnemyKind.funerys ||
        LiteEnemyKind.vegliante ||
        LiteEnemyKind.vesanybel ||
        LiteEnemyKind.sacrycrab ||
        LiteEnemyKind.gelycryn ||
        LiteEnemyKind.thalvyr ||
        LiteEnemyKind.lapysrieth ||
        LiteEnemyKind.nymboryth ||
        LiteEnemyKind.aerovyr ||
        LiteEnemyKind.guardianoLunare ||
        LiteEnemyKind.guardiaLunare:
      _construct(canvas, step);
    case LiteEnemyKind.ragnoSaldatore:
      _forgeSpider(canvas, step);
    case LiteEnemyKind.miruscyrus:
      _pistonMantis(canvas, step);
    case LiteEnemyKind.dronePostea:
      _posteaDrone(canvas, step);
    case LiteEnemyKind.luce:
    case LiteEnemyKind.ombra:
    case LiteEnemyKind.veyrth:
    case LiteEnemyKind.minionVeyrth:
    case LiteEnemyKind.ecoSpeculare:
      _eliteSpecter(canvas, kind, step);
  }
}

void _bandit(
  Canvas canvas,
  bool tall,
  double step, {
  required bool cannonRaised,
  bool showFirearm = true,
}) {
  const fur = Color(0xff977068);
  const litFur = Color(0xffddac82);
  const cloth = Color(0xff5c5960);
  const rust = Color(0xff9c4c46);
  final shoulders = tall ? .62 : .44;
  _lines(
    canvas,
    [
      const Offset(-.24, -.24),
      const Offset(-.70, -.21),
      Offset(-1.00, -.37 + step),
      const Offset(-1.05, -.57),
    ],
    fur,
    .087,
  );
  for (final side in [-1.0, 1.0]) {
    final legX = (tall ? .26 : .19) * side;
    _poly(
      canvas,
      [
        Offset(legX - .12, -.61),
        Offset(legX + .13, -.53),
        Offset(legX + .16, -.09 + step * side),
        Offset(legX + .20, .014 + step * side),
        Offset(legX - .15, .004 + step * side),
      ],
      litFur,
      stroke: _ink,
    );
  }
  _poly(
    canvas,
    [
      Offset(-shoulders, -.93),
      const Offset(-.21, -1.18),
      const Offset(.22, -1.13),
      Offset(shoulders, -.91),
      const Offset(.27, -.47),
      const Offset(-.22, -.43),
    ],
    cloth,
    stroke: _ink,
  );
  _poly(
    canvas,
    [
      Offset(-shoulders, -.88),
      const Offset(-.39, -.65),
      const Offset(-.20, -.76),
      const Offset(-.03, -.92),
      const Offset(.26, -.92),
      Offset(shoulders + .06, -.68),
      Offset(shoulders - .01, -.55),
      const Offset(.24, -.63),
      const Offset(.08, -.73),
      const Offset(-.29, -.55),
      Offset(-shoulders - .06, -.71),
    ],
    fur,
    stroke: _ink,
  );
  _dryBrush(
    canvas,
    Offset(-shoulders + .08, -.82),
    const Offset(.079, .049),
    const Offset(.12, -.021),
    litFur.withValues(alpha: .75),
    5,
  );
  _poly(canvas, [
    Offset(shoulders - .24, -.83),
    Offset(shoulders - .06, -.73),
    Offset(shoulders, -.66),
    Offset(shoulders - .04, -.55),
    const Offset(.26, -.64),
    const Offset(.19, -.72),
  ], const Color(0xff593941));
  _poly(
    canvas,
    const [
      Offset(-.33, -.55),
      Offset(-.13, -.48),
      Offset(.25, -.48),
      Offset(.30, -.37),
      Offset(-.38, -.46),
    ],
    const Color(0xffa56b50),
    stroke: _ink,
  );
  _oval(canvas, const Offset(.05, -.47), .14, .12, _sand, stroke: _ink);
  _poly(
    canvas,
    const [
      Offset(-.32, -1.19),
      Offset(.35, -1.18),
      Offset(.27, -1.0),
      Offset(.00, -1.04),
      Offset(-.42, -.87),
      Offset(-.55, -1.10),
    ],
    rust,
    stroke: _ink,
  );

  if (!tall) {
    _poly(
      canvas,
      const [
        Offset(-.43, -1.19),
        Offset(-.40, -1.60),
        Offset(-.17, -1.77),
        Offset(.16, -1.75),
        Offset(.43, -1.55),
        Offset(.47, -1.34),
        Offset(.22, -1.42),
        Offset(-.18, -1.34),
      ],
      const Color(0xff736342),
      stroke: _ink,
    );
    _poly(canvas, const [
      Offset(-.36, -1.58),
      Offset(-.17, -1.70),
      Offset(.14, -1.73),
      Offset(.32, -1.59),
      Offset(.05, -1.57),
      Offset(-.16, -1.53),
    ], const Color(0xffa28a59));
    _dryBrush(
      canvas,
      const Offset(-.20, -1.66),
      const Offset(.071, .005),
      const Offset(.13, .056),
      const Color(0xff4d443b),
      5,
      width: .025,
    );
  }
  for (final x in [-.31, .31]) {
    _oval(canvas, Offset(x, -1.52 + step * .18), .31, .34, fur, stroke: _ink);
    _oval(canvas, Offset(x, -1.51 + step * .18), .185, .207, rust);
  }
  _poly(
    canvas,
    const [
      Offset(-.37, -1.51),
      Offset(-.18, -1.62),
      Offset(.20, -1.62),
      Offset(.40, -1.48),
      Offset(.37, -1.24),
      Offset(.17, -1.13),
      Offset(-.14, -1.14),
      Offset(-.35, -1.20),
    ],
    fur,
    stroke: _ink,
  );
  _oval(canvas, const Offset(.19, -1.25), .40, .23, litFur);
  _dryBrush(
    canvas,
    const Offset(-.17, -1.26),
    const Offset(.052, .016),
    const Offset(-.084, .072),
    const Color(0xff66454a),
    6,
  );
  _oval(canvas, const Offset(.34, -1.28), .118, .088, _ink);
  _lines(canvas, const [Offset(-.04, -1.43), Offset(.12, -1.37)], _ink, .088);
  _lines(canvas, const [Offset(.20, -1.38), Offset(.33, -1.43)], _ink, .081);
  _oval(canvas, const Offset(.11, -1.38), .062, .037, _sand);
  _oval(canvas, const Offset(.25, -1.39), .061, .041, _sand);
  for (var i = 0; i < 2; i++) {
    _lines(
      canvas,
      [const Offset(.33, -1.23), Offset(.50, -1.21 + i * .09)],
      litFur,
      .026,
    );
  }
  _oval(canvas, const Offset(.24, -1.15), .055, .081, const Color(0xfff4e0ae));

  if (cannonRaised) {
    _poly(
      canvas,
      const [
        Offset(.44, -.84),
        Offset(.64, -.93),
        Offset(.69, -1.21),
        Offset(.65, -1.47),
        Offset(.51, -1.49),
        Offset(.48, -1.25),
        Offset(.35, -1.13),
      ],
      fur,
      stroke: _ink,
    );
    _dryBrush(
      canvas,
      const Offset(.60, -1.31),
      const Offset(-.017, .062),
      const Offset(.082, .089),
      litFur,
      4,
    );
  }
  if (!showFirearm) return;
  canvas.save();
  if (cannonRaised) {
    canvas.translate(.54, -1.53);
    canvas.rotate(-.30);
    canvas.translate(-.54, .90);
  }
  final gunLength = tall ? 1.28 : .89;
  final gunWidth = tall ? .47 : .145;
  _poly(
    canvas,
    [
      const Offset(-.43, -.72),
      const Offset(-.46, -.86),
      Offset(gunLength, -.90 - gunWidth / 2),
      Offset(gunLength + .08, -.89 + gunWidth / 2),
      const Offset(.30, -.72),
    ],
    const Color(0xff603d38),
    stroke: _ink,
    width: .064,
  );
  _poly(canvas, [
    const Offset(-.36, -.78),
    const Offset(-.13, -.76),
    Offset(gunLength, -.92 + gunWidth * .27),
    Offset(gunLength, -.89 + gunWidth / 2),
    const Offset(.19, -.72),
  ], const Color(0xff382835));
  _lines(
    canvas,
    [const Offset(-.09, -.80), Offset(gunLength, -.90 - gunWidth * .22)],
    (cannonRaised ? _ember : _sand).withValues(alpha: .88),
    tall ? .09 : .046,
  );
  final inkBrass = Color.lerp(_sand, const Color(0xff6e403c), .42)!;
  for (var index = 0; index < (tall ? 3 : 2); index++) {
    final x = .40 + index * .21;
    _lines(
      canvas,
      [
        Offset(x, -.88 - gunWidth * .32),
        Offset(x + .033, -.895 + gunWidth * .27),
      ],
      inkBrass,
      tall ? .086 : .042,
    );
  }
  _oval(
    canvas,
    Offset(gunLength, -.9),
    tall ? .23 : .108,
    gunWidth,
    _ink,
    stroke: _sand,
    strokeWidth: tall ? .071 : .027,
  );
  if (cannonRaised) {
    _oval(canvas, Offset(gunLength + .031, -.9), .11, .17, _ember);
    _dryBrush(
      canvas,
      Offset(gunLength - .03, -1.09),
      const Offset(.039, .063),
      const Offset(.18, -.11),
      _ember.withValues(alpha: .76),
      5,
    );
  }
  canvas.restore();
}

void _forestDemon(Canvas canvas, bool baby, double step) {
  const plates = Color(0xff9a694a);
  const scale = Color(0xff5d5440);
  const horn = Color(0xffd5a678);
  _poly(
    canvas,
    const [
      Offset(-.45, -.67),
      Offset(-.92, -.82),
      Offset(-1.29, -.70),
      Offset(-1.49, -.45),
      Offset(-1.38, -.24),
      Offset(-1.52, -.15),
      Offset(-1.63, -.42),
      Offset(-1.44, -1.01),
      Offset(-.61, -1.04),
    ],
    scale,
    stroke: _ink,
  );
  for (final i in [0, 1, 2, 3]) {
    final foot = -.68 + i * .41;
    final bend = i.isEven ? step : -step;
    _poly(
      canvas,
      [
        Offset(foot - .21, -.82 + bend),
        Offset(foot + .13, -.86),
        Offset(foot + .27, -.16 + bend),
        Offset(foot + .23, -.06 + bend),
        Offset(foot - .16, -.06 + bend),
        Offset(foot - .23, -.30),
      ],
      i.isEven ? scale : plates,
      stroke: _ink,
    );
    _poly(
      canvas,
      [
        Offset(foot + .05, -.11 + bend),
        Offset(foot + .27, -.16 + bend),
        Offset(foot + .19, .03 + bend),
      ],
      horn,
      stroke: _ink,
      width: .035,
    );
  }
  _poly(
    canvas,
    const [
      Offset(-.74, -.66),
      Offset(-.90, -.92),
      Offset(-.65, -1.19),
      Offset(-.23, -1.29),
      Offset(.02, -1.16),
      Offset(.52, -1.34),
      Offset(.73, -1.18),
      Offset(.77, -.77),
      Offset(.34, -.48),
      Offset(-.34, -.57),
    ],
    scale,
    stroke: _ink,
  );
  for (var i = 0; i < 6; i++) {
    final x = -.74 + i * .24;
    _poly(
      canvas,
      [
        Offset(x - .03, -.91),
        Offset(x - .05, -1.22),
        Offset(x + .12, -1.32),
        Offset(x + .35, -1.08),
        Offset(x + .24, -.81),
        Offset(x + .12, -.88),
      ],
      i.isEven ? plates : scale,
      stroke: _ink,
      width: .039,
    );
    _dryBrush(
      canvas,
      Offset(x + .049, -1.122),
      const Offset(.043, .043),
      const Offset(.088, .086),
      const Color(0xff3e302d),
      3,
      width: .027,
    );
  }
  _poly(
    canvas,
    [
      const Offset(.17, -1.28),
      const Offset(.20, -1.55),
      Offset(.49, baby ? -1.55 : -1.64),
      const Offset(.83, -1.51),
      const Offset(1.02, -1.22),
      const Offset(1.00, -.97),
      const Offset(.78, -.87),
      const Offset(.46, -.94),
      const Offset(.32, -1.02),
    ],
    plates,
    stroke: _ink,
  );
  _poly(
    canvas,
    const [
      Offset(.39, -1.52),
      Offset(.20, -1.86),
      Offset(-.01, -1.80),
      Offset(.06, -1.65),
      Offset(.28, -1.40),
    ],
    horn,
    stroke: _ink,
  );
  _poly(
    canvas,
    const [
      Offset(.67, -1.46),
      Offset(.79, -1.83),
      Offset(.99, -1.82),
      Offset(.96, -1.59),
      Offset(.81, -1.41),
    ],
    horn,
    stroke: _ink,
  );
  _poly(
    canvas,
    [
      const Offset(.82, -1.23),
      Offset(1.10, baby ? -1.48 : -1.66),
      const Offset(1.18, -1.59),
      const Offset(1.10, -1.26),
      const Offset(.96, -1.10),
    ],
    horn,
    stroke: _ink,
  );
  _lines(canvas, const [Offset(.56, -1.33), Offset(.72, -1.27)], _ink, .10);
  _oval(canvas, const Offset(.69, -1.29), .095, .054, _sand);
  _lines(canvas, const [Offset(.85, -1.38), Offset(.93, -1.34)], _ink, .084);
  _oval(canvas, const Offset(.907, -1.35), .064, .038, _sand);
  _poly(canvas, const [
    Offset(.35, -1.20),
    Offset(.58, -1.14),
    Offset(.68, -1.14),
    Offset(.83, -1.06),
    Offset(.59, -1.053),
    Offset(.53, -.972),
    Offset(.40, -1.03),
  ], const Color(0xff54372f));
  _dryBrush(
    canvas,
    const Offset(.38, -1.30),
    const Offset(.064, .055),
    const Offset(.07, -.061),
    horn.withValues(alpha: .67),
    5,
  );
  _lines(
    canvas,
    [const Offset(.63, -1.04), Offset(1.0, -1.055 - step)],
    _ink,
    .087,
  );
  _poly(canvas, const [
    Offset(.84, -1.05),
    Offset(.94, -1.06),
    Offset(.91, -.97),
  ], horn);
}

const _copper = Color(0xffa86145);
const _copperEdge = Color(0xffdb915e);
const _posteaSteel = Color(0xff63586a);
const _plasma = Color(0xff87ded1);

void _forgeSpider(Canvas canvas, double step) {
  final tail = [
    const Offset(-.59, -.67),
    const Offset(-1.02, -.71),
    const Offset(-1.24, -1.03),
    const Offset(-1.11, -1.30),
    Offset(-.82, -1.33 + step),
    Offset(-.67, -1.16 + step),
  ];
  _lines(canvas, tail, _ink, .245);
  _lines(canvas, tail, _posteaSteel, .145);
  _dryBrush(
    canvas,
    const Offset(-1.18, -1.12),
    const Offset(.089, -.052),
    const Offset(.076, .136),
    _copperEdge,
    5,
  );
  _oval(canvas, tail.last, .16, .16, _plasma, stroke: _ink);
  for (var i = 0; i < 8; i++) {
    final farSide = i < 4;
    final x = -.62 + i.remainder(4) * .29;
    final s = (i.isEven ? step : -step);
    final link = [
      Offset(x, -.77),
      Offset(x + .105, farSide ? -.54 : -.44),
      Offset(x + (farSide ? -.34 : .03), (farSide ? -.38 : -.04) + s),
    ];
    _lines(canvas, link, _ink, .174);
    _lines(canvas, link, farSide ? _posteaSteel : _copper, .098);
    _oval(
      canvas,
      link[1],
      .145,
      .145,
      farSide ? _copper : _copperEdge,
      stroke: _ink,
      strokeWidth: .037,
    );
  }
  _poly(
    canvas,
    const [
      Offset(-.80, -.72),
      Offset(-.64, -1.04),
      Offset(-.40, -1.15),
      Offset(.26, -1.18),
      Offset(.56, -.99),
      Offset(.54, -.77),
      Offset(.31, -.59),
      Offset(-.47, -.56),
    ],
    _copper,
    stroke: _ink,
    width: .063,
  );
  _lines(
    canvas,
    const [
      Offset(-.65, -.89),
      Offset(-.37, -.98),
      Offset(-.15, -.91),
      Offset(.05, -1.02),
      Offset(.29, -.98),
      Offset(.43, -.88),
    ],
    _ink,
    .137,
  );
  _lines(
    canvas,
    const [
      Offset(-.38, -.98),
      Offset(-.15, -.91),
      Offset(.05, -1.02),
      Offset(.26, -.98),
    ],
    _copperEdge,
    .034,
  );
  _dryBrush(
    canvas,
    const Offset(-.60, -.84),
    const Offset(.122, .019),
    const Offset(.119, .126),
    const Color(0xff54313b),
    8,
    width: .028,
  );
  _poly(
    canvas,
    const [
      Offset(.31, -.94),
      Offset(.64, -1.09),
      Offset(.94, -1.01),
      Offset(.88, -.87),
      Offset(.63, -.84),
      Offset(.72, -.74),
      Offset(.81, -.80),
      Offset(.78, -.64),
      Offset(.55, -.68),
    ],
    _copperEdge,
    stroke: _ink,
  );
  _oval(canvas, const Offset(.76, -.97), .09, .049, _ink);
}

void _pistonMantis(Canvas canvas, double step) {
  for (var i = 0; i < 4; i++) {
    final x = -.64 + i * .22;
    final leg = [
      Offset(x, -.72),
      Offset(x - .17, -.47),
      Offset(x - .37, step * i * .6),
    ];
    _lines(canvas, leg, _ink, .19);
    _lines(canvas, leg, i.isEven ? _posteaSteel : _copper, .094);
    _oval(
      canvas,
      leg[1],
      .14,
      .15,
      _copperEdge,
      stroke: _ink,
      strokeWidth: .035,
    );
  }
  _poly(
    canvas,
    const [
      Offset(-1.01, -.83),
      Offset(-.49, -1.22),
      Offset(-.17, -1.30),
      Offset(.23, -1.67),
      Offset(.60, -1.61),
      Offset(.71, -1.28),
      Offset(.17, -.95),
      Offset(-.38, -.59),
    ],
    _copper,
    stroke: _ink,
    width: .083,
  );
  _poly(
    canvas,
    const [
      Offset(.23, -1.29),
      Offset(-.22, -1.29),
      Offset(-.75, -1.49),
      Offset(-1.37, -1.86),
      Offset(-.63, -1.78),
      Offset(-.09, -1.58),
    ],
    _posteaSteel,
    stroke: _ink,
    width: .062,
  );
  _poly(
    canvas,
    const [
      Offset(.11, -1.31),
      Offset(-.56, -1.25),
      Offset(-1.37, -1.36),
      Offset(-.94, -1.58),
      Offset(-.50, -1.57),
      Offset(-.11, -1.51),
    ],
    _posteaSteel,
    stroke: _ink,
  );
  _dryBrush(
    canvas,
    const Offset(-1.13, -1.37),
    const Offset(.113, -.018),
    const Offset(.18, -.073),
    _copperEdge,
    8,
    width: .027,
  );
  for (var i = 0; i < 2; i++) {
    final lead = Offset(i * .35, -i * .17 + (i.isEven ? step : -step));
    _actor(canvas, lead, 1, 1, () {
      _lines(
        canvas,
        const [Offset(.24, -1.22), Offset(.36, -.77), Offset(.67, -.93)],
        _ink,
        .224,
      );
      _lines(
        canvas,
        const [Offset(.24, -1.22), Offset(.36, -.77), Offset(.67, -.93)],
        _copper,
        .120,
      );
      _poly(
        canvas,
        const [
          Offset(.63, -1.00),
          Offset(.83, -.91),
          Offset(.99, -.67),
          Offset(1.03, -.34),
          Offset(.88, -.11),
          Offset(.90, -.48),
          Offset(.79, -.64),
          Offset(.66, -.68),
          Offset(.72, -.79),
        ],
        _copperEdge,
        stroke: _ink,
      );
    });
  }
  _poly(
    canvas,
    const [
      Offset(.28, -1.71),
      Offset(.59, -1.75),
      Offset(.84, -1.52),
      Offset(.72, -1.31),
      Offset(.46, -1.42),
    ],
    _posteaSteel,
    stroke: _ink,
  );
  _lines(
    canvas,
    const [Offset(.59, -1.60), Offset(.74, -1.52)],
    _copperEdge,
    .058,
  );
  _lines(
    canvas,
    const [Offset(.58, -1.69), Offset(.48, -1.99), Offset(.26, -2.12)],
    _copperEdge,
    .04,
  );
  _lines(
    canvas,
    const [Offset(.65, -1.69), Offset(.79, -1.96), Offset(1.02, -2.05)],
    _copperEdge,
    .038,
  );
}

void _posteaDrone(Canvas canvas, double step) {
  canvas.translate(0, step * 1.7);
  _poly(
    canvas,
    const [
      Offset(-.81, -.60),
      Offset(-.65, -.91),
      Offset(-.30, -.81),
      Offset(-.04, -1.12),
      Offset(.32, -1.10),
      Offset(.57, -.90),
      Offset(.82, -.91),
      Offset(.92, -.66),
      Offset(.74, -.56),
      Offset(.55, -.65),
      Offset(.42, -.45),
      Offset(.10, -.37),
      Offset(-.35, -.51),
    ],
    _posteaSteel,
    stroke: _ink,
    width: .073,
  );
  _poly(
    canvas,
    const [
      Offset(-.41, -.62),
      Offset(-.12, -.75),
      Offset(.34, -.82),
      Offset(.66, -.75),
      Offset(.47, -.55),
      Offset(.11, -.46),
    ],
    _copper,
    stroke: _ink,
  );
  _lines(
    canvas,
    const [
      Offset(-.19, -.67),
      Offset(.09, -.68),
      Offset(.26, -.60),
      Offset(.48, -.67),
    ],
    _plasma,
    .047,
  );
  _dryBrush(
    canvas,
    const Offset(-.53, -.83),
    const Offset(.108, -.025),
    const Offset(.07, .115),
    _copperEdge,
    6,
  );
}

void _slime(Canvas canvas, double step) {
  final horizon = -.50 + step;
  _poly(
    canvas,
    [
      const Offset(-.56, -.10),
      Offset(-.43, horizon),
      Offset(-.23, horizon - .16),
      Offset(.17, horizon - .29),
      Offset(.41, horizon - .12),
      const Offset(.56, -.08),
      const Offset(.37, .01),
      const Offset(-.32, -.01),
    ],
    const Color(0xff655c9c),
    stroke: _ink,
  );
  _poly(canvas, [
    Offset(-.32, horizon),
    Offset(-.15, horizon - .14),
    Offset(.20, horizon - .17),
    Offset(.33, horizon - .09),
    const Offset(.16, -.32),
    const Offset(-.23, -.22),
  ], const Color(0xffa099cf));
  _oval(canvas, const Offset(.16, -.31), .102, .097, _ink);
  _oval(canvas, const Offset(.37, -.29), .102, .097, _ink);
  _lines(canvas, const [Offset(.21, -.18), Offset(.34, -.17)], _ink, .055);
}

void _construct(Canvas canvas, double step) {
  const iron = Color(0xff726779);
  const brass = Color(0xffad8875);
  for (final side in [-1.0, 1.0]) {
    final x = side * .19;
    _poly(
      canvas,
      [
        Offset(x - .15, -.58),
        Offset(x + .13, -.58),
        Offset(x + .16, -.12 + step * side),
        Offset(x + .23, -.01 + step * side),
        Offset(x - .17, -.01 + step * side),
      ],
      iron,
      stroke: _ink,
    );
    _poly(
      canvas,
      [
        Offset(side * .24, -.98),
        Offset(side * .58, -.96),
        Offset(side * .61, -.52 + step * side),
        Offset(side * .42, -.38 + step * side),
        Offset(side * .29, -.64),
      ],
      brass,
      stroke: _ink,
    );
  }
  _poly(
    canvas,
    const [
      Offset(-.39, -1.08),
      Offset(.34, -1.08),
      Offset(.44, -.60),
      Offset(-.34, -.45),
    ],
    iron,
    stroke: _ink,
  );
  _poly(
    canvas,
    const [
      Offset(.00, -.93),
      Offset(.11, -.82),
      Offset(.01, -.67),
      Offset(-.10, -.81),
    ],
    _violet,
    stroke: _ink,
  );
  _poly(
    canvas,
    const [
      Offset(-.25, -1.41),
      Offset(.26, -1.49),
      Offset(.38, -1.26),
      Offset(.25, -1.06),
      Offset(-.23, -1.12),
    ],
    brass,
    stroke: _ink,
  );
  _lines(canvas, const [Offset(-.11, -1.31), Offset(.24, -1.32)], _ink, .093);
  _lines(canvas, const [Offset(.05, -1.30), Offset(.20, -1.31)], _active, .040);
}

void _health(
  Canvas canvas,
  Offset at,
  double value,
  double size,
  _LifeBarRole role,
) {
  final r = Rect.fromCenter(center: at, width: .86 * size, height: .07);
  canvas.drawRect(r.inflate(.037), Paint()..color = _ink);
  canvas.drawRect(r, Paint()..color = role.track);
  canvas.drawRect(
    Rect.fromLTWH(r.left, r.top, r.width * value.clamp(0, 1), r.height),
    Paint()..color = role.fill,
  );
}

void _hit(Canvas canvas, Offset at, double size) {
  for (var i = -1; i <= 1; i++) {
    final p = at + Offset(i * .16 * size, -.30 * i);
    final end = p + Offset(.28 + (i.isEven ? .18 : 0), -.30 - size * .16);
    _lines(canvas, [p, end], _ink, .12);
    _lines(canvas, [p + const Offset(0, -.028), end], _ember, .045);
  }
}

void _arenaProp(
  Canvas canvas,
  ui.Image atlas,
  int frame,
  Offset at,
  double height,
  bool active, {
  bool shadow = true,
}) {
  final unit = atlas.height / 2;
  final w = height * 1.13;
  if (shadow) _shadow(canvas, at, w * .38, height * .13, alpha: .48);
  final paint = Paint()..filterQuality = FilterQuality.medium;
  if (!active) {
    paint.colorFilter = const ColorFilter.mode(
      Color(0xffa398aa),
      BlendMode.modulate,
    );
  }
  canvas.drawImageRect(
    atlas,
    Rect.fromLTWH((frame % 3) * unit, (frame ~/ 3) * unit, unit, unit),
    Rect.fromLTWH(at.dx - w / 2, at.dy - height * .96, w, height),
    paint,
  );
}

void _loot(
  Canvas canvas,
  LiteLoot loot,
  double time,
  ui.Image? gear,
  ui.Image? props,
  ui.Image? art,
  ui.Image? detail,
) {
  if (loot.weapon == LiteWeapon.armamentoNaturale) return;
  final at = _offset(loot.position);
  final (altitude, roll, sizeScale) = _lootMotion(loot, time);
  final p = at - Offset(0, altitude);
  _shadow(canvas, at, .25 + altitude * .08, .13, alpha: .56 - altitude * .21);
  _paintDropSignal(canvas, at, p, loot, time);
  canvas.save();
  canvas.translate(p.dx, p.dy);
  canvas.rotate(roll);
  canvas.scale(sizeScale);
  canvas.translate(-p.dx, -p.dy);
  _drawLootBody(canvas, loot, p, time, gear, props, art, detail);
  canvas.restore();
}

void _paintItemTexture(Canvas canvas, ui.Image image, Offset center, double size) {
  final width = image.width.toDouble();
  final height = image.height.toDouble();
  final scale = size / math.max(width, height);
  canvas.drawImageRect(
    image,
    Rect.fromLTWH(0, 0, width, height),
    Rect.fromCenter(center: center, width: width * scale, height: height * scale),
    _monsterSampler,
  );
}

void _drawLootBody(
  Canvas canvas,
  LiteLoot loot,
  Offset p,
  double time,
  ui.Image? gear,
  ui.Image? props,
  ui.Image? art,
  ui.Image? detail,
) {
  final dropArt = detail ?? (loot.kind == LiteLootKind.weapon ? gear : null);
  if (dropArt != null) {
    final size = loot.kind == LiteLootKind.refinedGreenGem ? 1.38 : 1.16;
    _paintItemTexture(canvas, dropArt, p - Offset(0, size * .24), size);
    return;
  }
  if (art != null) {
    final (index, size) = switch (loot.kind) {
      LiteLootKind.obser => (0, .73),
      LiteLootKind.scroll => (2, 1.16),
      LiteLootKind.greenStone => (1, .92),
      LiteLootKind.refinedGreenGem => (1, 1.35),
      LiteLootKind.lunarSymbol => (4, 1.34),
      _ => (-1, .0),
    };
    if (index >= 0) {
      final cell = art.width / 5.0;
      final target = Rect.fromCenter(
        center: p - Offset(0, size * .24),
        width: size,
        height: size,
      );
      canvas.drawImageRect(
        art,
        Rect.fromLTWH(index * cell, 0, cell, cell),
        target,
        Paint()..filterQuality = FilterQuality.medium,
      );
      return;
    }
  }
  if (props != null) {
    final item = switch (loot.kind) {
      LiteLootKind.healing || LiteLootKind.greenStone => (3, .78),
      LiteLootKind.refinedGreenGem => (4, .99),
      _ => null,
    };
    if (item != null) {
      _arenaProp(canvas, props, item.$1, p, item.$2, true, shadow: false);
      if (loot.weapon == null) return;
    }
  }
  _actor(canvas, p, 1, 1, () {
    switch (loot.kind) {
      case LiteLootKind.lunarSymbol:
        final metal = Paint()
          ..color = const Color(0xffc2c6ed)
          ..style = PaintingStyle.stroke
          ..strokeWidth = .06;
        canvas.drawCircle(Offset.zero, .09, metal);
        canvas.drawArc(
          const Rect.fromLTWH(-.34, -.19, .36, .38),
          1.13,
          4.02,
          false,
          metal,
        );
        canvas.drawArc(
          const Rect.fromLTWH(-.02, -.19, .36, .38),
          -2.02,
          4.02,
          false,
          metal,
        );
      case LiteLootKind.obser:
        _poly(
          canvas,
          const [
            Offset(-.16, 0),
            Offset(0, -.23),
            Offset(.19, -.02),
            Offset(.02, .20),
          ],
          _sand,
          stroke: _ink,
        );
        _lines(
          canvas,
          const [Offset(-.06, .02), Offset(.01, -.12), Offset(.10, .01)],
          const Color(0xffffe5ac),
          .043,
        );
      case LiteLootKind.scroll:
        _poly(
          canvas,
          const [
            Offset(-.22, -.14),
            Offset(.12, -.20),
            Offset(.23, .10),
            Offset(-.13, .20),
            Offset(-.22, .13),
            Offset(-.15, .04),
          ],
          const Color(0xffead3ae),
          stroke: _ink,
        );
        _lines(
          canvas,
          const [Offset(-.09, -.12), Offset(.05, .11), Offset(.14, .01)],
          loot.scroll == LiteScroll.raggioAlPlasma
              ? _plasma
              : const Color(0xff9a5360),
          .065,
        );
      case LiteLootKind.healing:
        _poly(
          canvas,
          const [
            Offset(-.14, .09),
            Offset(-.19, -.04),
            Offset(-.11, -.17),
            Offset(.01, -.16),
            Offset(.16, -.23),
            Offset(.17, -.05),
            Offset(.07, .13),
            Offset(-.04, .20),
          ],
          const Color(0xff567a65),
          stroke: _ink,
        );
        _lines(
          canvas,
          const [Offset(-.10, .09), Offset(.01, -.03), Offset(.09, -.12)],
          _active,
          .067,
        );
      case LiteLootKind.weapon:
        if (loot.weapon?.isBossLoot != true) {
          _poly(
            canvas,
            const [
              Offset(-.31, -.27),
              Offset(.17, -.32),
              Offset(.35, -.01),
              Offset(.21, .23),
              Offset(-.18, .31),
              Offset(-.34, .065),
            ],
            const Color(0xff42384b),
            stroke: _ink,
            width: .046,
          );
        }
        final weapon = loot.weapon;
        if (weapon != null) {
          _actor(
            canvas,
            const Offset(-.105, -.02),
            loot.weapon!.isBossLoot ? .74 : .56,
            loot.weapon!.isBossLoot ? .74 : .56,
            () {
              canvas.rotate(-.30);
              _paintWeaponItemFallback(canvas, weapon, _plasma);
            },
          );
        }
      case LiteLootKind.greenStone:
      case LiteLootKind.refinedGreenGem:
        _greenCrystal(
          canvas,
          Offset.zero,
          loot.kind == LiteLootKind.refinedGreenGem,
          time,
        );
    }
  });
}

void _greenCrystal(Canvas canvas, Offset at, bool refined, double time) {
  _actor(canvas, at, refined ? 1.45 : 1, refined ? 1.45 : 1, () {
    final luminous = refined
        ? const Color(0xffbcfac9)
        : const Color(0xff62c480);
    _poly(
      canvas,
      const [
        Offset(-.18, -.05),
        Offset(-.092, -.225),
        Offset(.118, -.191),
        Offset(.204, -.016),
        Offset(.013, .22),
      ],
      const Color(0xff254e43),
      stroke: _ink,
      width: .038,
    );
    _poly(canvas, const [
      Offset(-.18, -.05),
      Offset(-.092, -.225),
      Offset(.118, -.191),
      Offset(.044, -.019),
    ], luminous);
    _lines(
      canvas,
      const [Offset(.013, .18), Offset(.044, -.019), Offset(.19, -.02)],
      luminous.withValues(alpha: .55),
      .035,
    );
    if (refined) {
      final gleam = (.61 + math.sin(time * 5) * .23);
      final color = luminous.withValues(alpha: gleam);
      _lines(canvas, const [Offset(.21, -.29), Offset(.43, -.29)], color, .034);
      _lines(canvas, const [Offset(.32, -.42), Offset(.32, -.17)], color, .035);
    }
  });
}

void _portal(
  Canvas canvas,
  Offset at, {
  required bool active,
  required double time,
}) {
  _actor(canvas, at, 1, 1, () {
    final stone = active ? const Color(0xff678a85) : const Color(0xff58536e);
    _shadow(canvas, const Offset(0, .03), .96, .31, alpha: .65);
    _poly(
      canvas,
      const [
        Offset(-.76, .1),
        Offset(-.69, -1.21),
        Offset(-.47, -1.58),
        Offset(.41, -1.60),
        Offset(.74, -1.22),
        Offset(.78, .12),
        Offset(.48, .12),
        Offset(.48, -.94),
        Offset(.32, -1.19),
        Offset(-.30, -1.21),
        Offset(-.46, -.94),
        Offset(-.45, .12),
      ],
      stone,
      stroke: _ink,
      width: .08,
    );
    _poly(canvas, const [
      Offset(-.46, .03),
      Offset(-.44, -.90),
      Offset(-.29, -1.19),
      Offset(.32, -1.18),
      Offset(.47, -.94),
      Offset(.48, .03),
    ], active ? const Color(0xff335b61) : _ink);
    _lines(
      canvas,
      const [
        Offset(-.68, -.12),
        Offset(-.62, -1.14),
        Offset(-.40, -1.43),
        Offset(-.10, -1.45),
      ],
      Color.lerp(stone, _sand, .29)!,
      .061,
    );
    _dryBrush(
      canvas,
      const Offset(-.69, -.25),
      const Offset(.013, -.129),
      const Offset(.149, .057),
      _ink.withValues(alpha: .82),
      7,
      width: .035,
    );
    _dryBrush(
      canvas,
      const Offset(.48, -.30),
      const Offset(.014, -.118),
      const Offset(.182, -.039),
      _ink.withValues(alpha: .73),
      7,
      width: .035,
    );
    _poly(
      canvas,
      const [
        Offset(-.12, -1.62),
        Offset(.05, -1.67),
        Offset(.18, -1.57),
        Offset(.11, -1.35),
        Offset(-.04, -1.37),
        Offset(-.16, -1.46),
      ],
      active ? _active : const Color(0xffb0a292),
      stroke: _ink,
      width: .054,
    );
    if (active) {
      for (var i = 0; i < 3; i++) {
        final t = ((time * .44 + i / 3) % 1);
        _oval(
          canvas,
          Offset(0, -.28 - t * .52),
          .24 + t * .49,
          .13 + t * .16,
          _active.withValues(alpha: .19 + (1 - t) * .31),
        );
      }
      _lines(
        canvas,
        const [Offset(-.35, .09), Offset(.37, .09)],
        _active,
        .075,
      );
    }
  });
}

void _merchant(
  Canvas canvas,
  Offset at, {
  required bool active,
  required double time,
}) {
  _actor(canvas, at, 1, 1, () {
    _shadow(canvas, const Offset(0, .04), 1.1, .49, alpha: .66);
    _poly(
      canvas,
      const [
        Offset(-.93, -.17),
        Offset(-.83, -.88),
        Offset(.84, -.87),
        Offset(.94, -.22),
        Offset(.81, .14),
        Offset(-.79, .13),
      ],
      const Color(0xff735242),
      stroke: _ink,
    );
    _poly(
      canvas,
      const [
        Offset(-1.08, -.86),
        Offset(-.71, -1.50),
        Offset(.71, -1.50),
        Offset(1.10, -.86),
        Offset(.79, -.61),
        Offset(.39, -.75),
        Offset(.0, -.59),
        Offset(-.40, -.75),
        Offset(-.78, -.62),
      ],
      const Color(0xff885053),
      stroke: _ink,
      width: .073,
    );
    _lines(
      canvas,
      const [Offset(-.70, -1.34), Offset(.70, -1.34)],
      _sand.withValues(alpha: .70),
      .055,
    );
    _poly(canvas, const [
      Offset(-.68, -1.36),
      Offset(.70, -1.41),
      Offset(.995, -.87),
      Offset(.78, -.76),
      Offset(.365, -.88),
      Offset(-.14, -.82),
      Offset(-.59, -.91),
      Offset(-.86, -.83),
    ], const Color(0xff572f3b));
    _dryBrush(
      canvas,
      const Offset(-.67, -1.25),
      const Offset(.139, -.011),
      const Offset(.143, .342),
      const Color(0xffb87764),
      10,
      width: .045,
    );
    _dryBrush(
      canvas,
      const Offset(-.67, -.21),
      const Offset(.139, .014),
      const Offset(.07, .245),
      const Color(0xff492c31),
      10,
      width: .050,
    );
    _lines(
      canvas,
      const [Offset(-.69, -.44), Offset(.69, -.44)],
      const Color(0xffb38160),
      .16,
    );
    _oval(
      canvas,
      const Offset(-.49, -.48),
      .19,
      .30,
      const Color(0xffb28373),
      stroke: _ink,
    );
    _lines(
      canvas,
      const [Offset(-.55, -.61), Offset(-.49, -.66), Offset(-.44, -.59)],
      _sand,
      .041,
    );
    _lines(
      canvas,
      const [Offset(.24, -.50), Offset(.34, -.47), Offset(.41, -.51)],
      const Color(0xffc4a3ac),
      .031,
    );
    _oval(
      canvas,
      const Offset(.32, -.49),
      .23,
      .33,
      const Color(0xff8e6d91),
      stroke: _ink,
    );
    if (active) {
      final glow = .71 + math.sin(time * 4) * .12;
      _oval(
        canvas,
        const Offset(.79, -.73),
        .49,
        .50,
        _sand.withValues(alpha: glow * .25),
      );
      _oval(canvas, const Offset(.79, -.76), .14, .20, _sand, stroke: _ink);
    }
  });
}

void _reticle(Canvas canvas, Offset at, LiteWeapon weapon) {
  final color = weapon.isPostea
      ? _plasma
      : weapon == LiteWeapon.scettro
      ? const Color(0xffd9c6ff)
      : const Color(0xfff2dec3);
  final lines = [
    [at + const Offset(-.20, 0), at + const Offset(-.07, 0)],
    [at + const Offset(.07, 0), at + const Offset(.20, 0)],
    [at + const Offset(0, -.22), at + const Offset(0, -.08)],
    [at + const Offset(0, .08), at + const Offset(0, .22)],
  ];
  for (final line in lines) {
    _lines(canvas, line, _ink, .08);
    _lines(canvas, line, color, .036);
  }
}

void _paintArenaEvent(Canvas canvas, LiteArenaEvent event) {
  final center = _offset(event.center);
  final color = switch (event.kind) {
    LiteArenaEventKind.pressa => const Color(0xfff2bd76),
    LiteArenaEventKind.braci => const Color(0xffff9069),
    LiteArenaEventKind.sciroppo => const Color(0xffeab685),
    LiteArenaEventKind.sigillo => const Color(0xffc8a3ec),
  };
  final box = Rect.fromCenter(
    center: center,
    width: event.xRadius * 2,
    height: event.yRadius * 2,
  );
  final path = Path();
  if (event.isLane) {
    path.addRect(box);
  } else {
    path.addOval(box);
  }
  canvas.drawPath(
    path,
    Paint()
      ..color = color.withValues(
        alpha: event.active ? .31 * (1.0 - event.phase / 2) : .09,
      ),
  );
  canvas.drawPath(
    path,
    Paint()
      ..color = color.withValues(
        alpha: event.active ? .86 : .56 + .31 * event.phase,
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = .085,
  );
  canvas.save();
  canvas.clipPath(path);
  for (var x = box.left - box.height; x < box.right; x += .48) {
    _lines(
      canvas,
      [Offset(x, box.bottom), Offset(x + box.height, box.top)],
      color.withValues(alpha: event.active ? .32 : .15),
      .049,
    );
  }
  canvas.restore();
  if (!event.active) {
    _oval(
      canvas,
      center,
      .39 + .38 * event.phase,
      .29 + .22 * event.phase,
      color.withValues(alpha: .72),
    );
  }
}

void _paintGroundShot(Canvas canvas, Offset at, LiteGroundShot ground) {
  final alpha = (ground.remaining / .35).clamp(0.0, 1.0);
  if (ground.miasma) {
    _paintMiasmaGround(canvas, at, alpha);
    return;
  }
  final pigment = ground.sticky
      ? const Color(0xffc49245)
      : const Color(0xff523024);
  final light = ground.sticky
      ? const Color(0xfff5d27d)
      : const Color(0xffa36341);
  final path = [
    at + const Offset(-1.36, -.45),
    at + const Offset(-.86, -1.07),
    at + const Offset(-.16, -.96),
    at + const Offset(.71, -1.22),
    at + const Offset(1.31, -.68),
    at + const Offset(1.14, -.1),
    at + const Offset(1.39, .59),
    at + const Offset(.75, 1.03),
    at + const Offset(.08, .84),
    at + const Offset(-.72, 1.05),
    at + const Offset(-1.26, .54),
  ];
  _poly(
    canvas,
    path,
    pigment.withValues(alpha: alpha * .85),
    stroke: _ink.withValues(alpha: alpha * .77),
    width: .10,
  );
  _lines(
    canvas,
    [
      at + const Offset(-.79, -.61),
      at + const Offset(-.29, -.42),
      at + const Offset(.1, -.64),
    ],
    light.withValues(alpha: alpha * .76),
    .08,
  );
  _oval(
    canvas,
    at + const Offset(.56, .22),
    .23,
    .18,
    light.withValues(alpha: alpha * .48),
  );
}

void _paintMudOnScreen(Canvas canvas, Size size, double remaining) {
  final slide = ((.31 - remaining) / .31).clamp(0.0, 1.0);
  canvas.save();
  canvas.scale(size.width, size.height);
  canvas.translate(0, slide * slide * 1.12);
  final coverage = Path()
    ..moveTo(-.06, -.08)
    ..lineTo(1.08, -.08)
    ..lineTo(1.08, .64)
    ..cubicTo(.92, .86, .79, .42, .72, .60)
    ..cubicTo(.57, .96, .53, .58, .45, .71)
    ..cubicTo(.31, .86, .31, .55, .22, .77)
    ..cubicTo(.08, 1.02, .08, .78, -.07, 1.10)
    ..close();
  final opacity = 1 - slide * .32;
  canvas.drawPath(
    coverage,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xff291310), Color(0xf878422a), Color(0xff361b17)],
      ).createShader(const Rect.fromLTRB(0, 0, 1, 1)),
  );
  final dark = Paint()
    ..color = const Color(0xff44241d).withValues(alpha: .78 * opacity);
  final light = Paint()
    ..color = const Color(0xffbc7850).withValues(alpha: .6 * opacity);
  final random = math.Random(376);
  for (var i = 0; i < 22; i++) {
    final x = random.nextDouble();
    final y = random.nextDouble() * .53;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(x, y),
        width: .018 + random.nextDouble() * .083,
        height: .019 + random.nextDouble() * .23,
      ),
      i % 3 == 0 ? light : dark,
    );
  }
  for (var i = 0; i < 7; i++) {
    final x = .04 + i * .141;
    final y = .72 + random.nextDouble() * .27;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(x, y),
        width: .015 + random.nextDouble() * .04,
        height: .04 + random.nextDouble() * .07,
      ),
      dark,
    );
  }
  canvas.restore();
}

void _paintTimedConditions(Canvas canvas, Offset at, LiteConditionTimers timer) {
  final chill = timer.grade(LiteCondition.rallentamentoGelido);
  if (chill > 0) {
    final ring = Rect.fromCenter(center: at, width: 1.24, height: .33);
    canvas.drawOval(ring, Paint()
      ..color = const Color(0xff9ee4f5).withValues(alpha: .23 + chill * .19)
      ..style = PaintingStyle.stroke
      ..strokeWidth = timer.frozen ? .12 : .055);
    if (timer.frozen) {
      final left = at - const Offset(.45, .05);
      final right = at + const Offset(.43, -.04);
      const ice = Color(0xffc7f3ff);
      _inkSlash(canvas, left, left + const Offset(-.10, -.45), ice, .095);
      _inkSlash(canvas, right, right + const Offset(.10, -.50), ice, .090);
    }
  }
  final poison = timer.remaining(LiteCondition.avvelenato);
  if (poison > 0) {
    final alpha = math.min(poison, 1) * .68;
    final ring = Rect.fromCenter(center: at, width: 1.24, height: .33);
    canvas.drawOval(ring, Paint()
      ..color = const Color(0xff6a8845).withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .055);
  }
  final acid = timer.remaining(LiteCondition.corrosione);
  if (acid > 0) {
    final phase = (LiteCondition.corrosione.duration - acid) % 1;
    final color = const Color(0xffe6f576).withValues(alpha: .44 + .45 * (1 - phase));
    final left = at - Offset(.56 + .10 * phase, .14 + .50 * phase);
    final right = at + Offset(.47 + .10 * phase, -.38 - .55 * phase);
    _inkSlash(canvas, left, left + const Offset(.11, -.19), color, .073);
    _inkSlash(canvas, right, right + const Offset(.12, -.18), color, .068);
  }
}

void _projectile(
  Canvas canvas,
  LiteProjectile projectile, {
  LiteInkFinish finish = LiteInkFinish.canonica,
  double animationLead = 0,
  Offset? returnTarget,
  ui.Image? weaponArt,
}) {
  final p = _offset(projectile.position);
  final heading = _offset(projectile.direction);
  switch (projectile.kind) {
    case LiteProjectileKind.solrelDisc:
      _paintSolrelDisc(canvas, p, heading, projectile.age);
      return;
    case LiteProjectileKind.looseRock:
      final tail = p - heading * .70;
      _lines(canvas, [tail, p - heading * .13], const Color(0x968a7778), .048);
      _paintLooseProp(
        canvas,
        p,
        projectile.loosePropKind,
        flight: math.atan2(heading.dy, heading.dx) + projectile.age * 12,
      );
      return;
    case LiteProjectileKind.normal when projectile.relicWeapon != null:
    case LiteProjectileKind.chakram:
      _paintReturningWeaponFlight(
        canvas,
        p,
        heading,
        projectile.age + animationLead,
        returnTarget,
        art: weaponArt,
        relicWeapon: projectile.relicWeapon,
      );
      return;
    case LiteProjectileKind.solarBolt || LiteProjectileKind.solarRay:
      final ray = projectile.kind == LiteProjectileKind.solarRay;
      final tail = p - heading * (ray ? 1.9 : .55);
      _inkSlash(
        canvas,
        tail,
        p + heading * .21,
        const Color(0xff693a20),
        ray ? .35 : .12,
      );
      _inkSlash(
        canvas,
        tail + heading * .15,
        p + heading * .18,
        const Color(0xffe6a94a),
        ray ? .21 : .08,
      );
      _inkSlash(
        canvas,
        tail + heading * .35,
        p,
        const Color(0xffffe7a4),
        ray ? .09 : .034,
      );
    case LiteProjectileKind.posteaRay:
      final (edge, light, core) = switch (finish) {
        LiteInkFinish.canonica || LiteInkFinish.tattica => (
          const Color(0x9951b3bd),
          const Color(0xff54d9df),
          const Color(0xffdbfff4),
        ),
        LiteInkFinish.cremisi => (
          const Color(0x99ad462a),
          const Color(0xffff9b51),
          const Color(0xffffe1aa),
        ),
        LiteInkFinish.patina => (
          const Color(0x996cab98),
          const Color(0xff86f0bd),
          const Color(0xffdcffe6),
        ),
      };
      final tail = p - heading * .94;
      _inkSlash(canvas, tail, p + heading * .18, edge, .19);
      _inkSlash(canvas, tail + heading * .13, p + heading * .16, light, .095);
      _inkSlash(canvas, tail + heading * .30, p, core, .046);
    case LiteProjectileKind.egg || LiteProjectileKind.posteaEgg:
      final mechanical = projectile.kind == LiteProjectileKind.posteaEgg;
      final planted = projectile.eggFuse;
      final at =
          p -
          Offset(
            0,
            planted == null ? .40 + math.sin(projectile.age * 10) * .14 : .10,
          );
      _shadow(canvas, p, .16, .075);
      _oval(
        canvas,
        at,
        mechanical ? .35 : .29,
        mechanical ? .43 : .36,
        mechanical ? const Color(0xff8e673b) : const Color(0xffdfbd8a),
        stroke: const Color(0xff2b1920),
        strokeWidth: .054,
      );
      _inkSlash(
        canvas,
        at + const Offset(-.06, -.04),
        at + const Offset(.035, -.11),
        planted != null && (projectile.age * 14).floor().isEven
            ? const Color(0xffef8d63)
            : mechanical
            ? const Color(0xff5ce6d8)
            : const Color(0xfff8dda7),
        mechanical ? .060 : .045,
      );
    case LiteProjectileKind.lunarCrescent:
      final sweep = Rect.fromCenter(center: p, width: .4, height: .4);
      final dawn = Paint()
        ..color = const Color(0xffc6c7ff)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .068;
      canvas.drawArc(
        sweep,
        math.atan2(heading.dy, heading.dx) - 1.18,
        2.36,
        false,
        dawn,
      );
      _inkSlash(canvas, p - heading * .55, p, const Color(0x80ba8aee), .09);
    case LiteProjectileKind.spiral:
      _inkSlash(
        canvas,
        p - heading * .38,
        p + heading * .13,
        const Color(0xffb99df9),
        .076,
      );
      canvas.drawCircle(p, .105, Paint()..color = const Color(0xffe5d7ff));
    case LiteProjectileKind.inkEmber:
      final side = Offset(-heading.dy, heading.dx);
      final flicker = .05 * math.sin(projectile.age * 22);
      _poly(
        canvas,
        [
          p + heading * .38,
          p + side * .25,
          p - heading * .37 + side * (.16 + flicker),
          p - heading * .91 + side * .24,
          p - heading * .62 - side * .08,
          p - heading * 1.12 - side * (.14 + flicker),
          p - heading * .26 - side * .29,
        ],
        const Color(0xffab3f31),
        stroke: const Color(0xff23121a),
        width: .076,
      );
      _poly(
        canvas,
        [
          p + heading * .31,
          p + side * .11,
          p - heading * .63 + side * .17,
          p - heading * .24 - side * .15,
        ],
        const Color(0xfff2a354),
        stroke: const Color(0xff673327),
        width: .032,
      );
      _inkSlash(
        canvas,
        p - heading * .17,
        p + heading * .27,
        const Color(0xfffbe09d),
        .091,
      );
      _inkSlash(
        canvas,
        p - heading * 1.25 + side * .21,
        p - heading * .96 + side * .16,
        const Color(0xddc2573b),
        .048,
      );
    case LiteProjectileKind.cartaLusier:
      _paintLusierCard(canvas, p, heading, projectile.age);
    case LiteProjectileKind.fireball || LiteProjectileKind.pattoFiamma:
      if (projectile.briganteFlame > 0) {
        _paintBriganteFlame(canvas, p, heading, projectile);
        return;
      }
      final seeking = projectile.kind == LiteProjectileKind.pattoFiamma;
      final a = projectile.age * 17;
      final side = Offset(-heading.dy, heading.dx);
      if (seeking) {
        for (var i = 0; i < 3; i++) {
          final flicker = math.sin(a - i * .79) * (.11 + i * .045);
          final from = p - heading * (.44 + i * .34) + side * flicker;
          _inkSlash(
            canvas,
            from,
            from - heading * (.55 - i * .075),
            const Color(0xffcd4950).withValues(alpha: .83 - i * .19),
            .18 - i * .045,
          );
          _inkSlash(
            canvas,
            from + side * .075,
            from - heading * .29,
            const Color(0xffefbd7d).withValues(alpha: .66 - i * .16),
            .065,
          );
        }
      }
      _poly(
        canvas,
        [
          p + heading * .21,
          p + side * .25,
          p - heading * .89 + side * .11,
          p - heading * .52 - side * .06,
          p - side * .25,
        ],
        const Color(0xffee612f),
        stroke: _ink,
        width: .045,
      );
      _poly(canvas, [
        p + heading * .19,
        p + side * .14,
        p - heading * .3,
        p - side * .14,
      ], const Color(0xffffc265));
      canvas.drawCircle(
        p + side * math.sin(a) * .05,
        .085,
        Paint()..color = const Color(0xffffedb4),
      );
    case LiteProjectileKind.mud || LiteProjectileKind.glue:
      final glue = projectile.kind == LiteProjectileKind.glue;
      final colors = glue
          ? (const Color(0xffdca653), const Color(0xffffdf94))
          : (const Color(0xff633825), const Color(0xffbb7548));
      _oval(canvas, p, .21, .15, colors.$1, stroke: _ink, strokeWidth: .04);
      _lines(canvas, [p - heading * .3, p + heading * .05], colors.$2, .065);
    case LiteProjectileKind.bomb:
      final lifted = p - Offset(0, .38 + .18 * math.sin(projectile.age * 6));
      _shadow(canvas, p, .23, .13);
      _oval(
        canvas,
        lifted,
        .28,
        .22,
        const Color(0xff3f2d38),
        stroke: _ink,
        strokeWidth: .06,
      );
      _lines(
        canvas,
        [
          lifted - const Offset(0, .09),
          lifted + const Offset(.09, -.28),
          lifted + const Offset(.16, -.31),
        ],
        _sand,
        .053,
      );
      canvas.drawCircle(
        lifted + const Offset(.16, -.31),
        .089,
        Paint()..color = _ember,
      );
    case LiteProjectileKind.scythe:
      _lines(
        canvas,
        [p - heading * .49, p],
        _plasma.withValues(alpha: .51),
        .12,
      );
      _actor(canvas, p, .68, .68, () {
        canvas.rotate(projectile.age * 15);
        canvas.translate(-.41, .14);
        _weapon(canvas, LiteWeapon.falceRunica, _plasma, _ink);
      });
      return;
    case LiteProjectileKind.pulse:
      _lines(
        canvas,
        [p - heading * .92, p],
        _plasma.withValues(alpha: .31),
        .14,
      );
      _lines(canvas, [p - heading * .73, p + heading * .13], _plasma, .07);
      _oval(canvas, p, .21, .18, const Color(0xffe9ffd9));
      return;
    case LiteProjectileKind.plasma:
      _paintPlasmaBolt(
        canvas,
        p,
        heading,
        projectile.age,
        projectile.fromEnemy,
      );
      return;
    case LiteProjectileKind.cannon:
      _lines(
        canvas,
        [p - heading * .74, p],
        _ember.withValues(alpha: .47),
        .22,
      );
      _oval(canvas, p, .66, .63, _ember.withValues(alpha: .44));
      _oval(
        canvas,
        p,
        .45,
        .43,
        const Color(0xff442d32),
        stroke: _ember,
        strokeWidth: .067,
      );
      _oval(canvas, p + heading * .17, .16, .15, _sand);
      return;
    case LiteProjectileKind.frostBolt ||
        LiteProjectileKind.plagueDart ||
        LiteProjectileKind.plagueAcidDart:
      final plague = projectile.kind != LiteProjectileKind.frostBolt;
      final tail = p - heading * .83;
      _inkSlash(canvas, tail, p + heading * .18,
        plague ? const Color(0xff374b25) : const Color(0xff2c475b), .115);
      _inkSlash(
        canvas,
        tail + heading * .24,
        p + heading * .21,
        plague ? const Color(0xffb9eb76) : const Color(0xffbfeaf0),
        .072,
      );
      if (projectile.kind == LiteProjectileKind.plagueAcidDart) {
        final side = Offset(-heading.dy, heading.dx);
        final at = p + heading * .18;
        _inkSlash(canvas, at + side * .17, at - side * .17,
          const Color(0xfff0ff86), .088);
      }
      return;
    case LiteProjectileKind.megaPolloSegugio:
      final trail = p - heading * .62;
      _inkSlash(canvas, trail, p + heading * .13, const Color(0xff176c6c), .15);
      _inkSlash(canvas, trail + heading * .15, p, const Color(0xff7af3dd), .068);
    case LiteProjectileKind.rifleBullet ||
        LiteProjectileKind.rifleCritical ||
        LiteProjectileKind.megaPolloRaffica:
      final critical = projectile.kind == LiteProjectileKind.rifleCritical;
      _lines(canvas, [p - heading * .87, p], critical ? _violet : _ember, .064);
      _oval(canvas, p, .19, .11, critical ? const Color(0xffe4d2ff) : _sand);
      return;
    case LiteProjectileKind.veyrthSphere:
      _inkSlash(canvas, p - heading * .68, p, const Color(0xff92466b), .16);
      _paintVeyrthSphere(canvas, p, 1, projectile.age * 17);
      return;
    case LiteProjectileKind.normal:
      break;
  }
  final tint = projectile.fromEnemy
      ? _ember
      : projectile.magic
      ? _violet
      : _sand;
  final tail = p - heading * (projectile.magic ? .68 : .34);
  _lines(canvas, [tail, p], tint.withValues(alpha: .37), .11);
  if (projectile.boomerang) {
    _actor(canvas, p, 1, 1, () {
      canvas.rotate(projectile.age * 19);
      _poly(
        canvas,
        const [
          Offset(-.24, .25),
          Offset(-.04, -.29),
          Offset(.29, -.12),
          Offset(.34, -.01),
          Offset(.06, -.08),
          Offset(-.13, .24),
        ],
        tint,
        stroke: _ink,
        width: .047,
      );
    });
    return;
  }
  final size = projectile.fromEnemy || projectile.magic ? .28 : .17;
  _oval(canvas, p, size * 2.0, size * 1.5, tint.withValues(alpha: .24));
  _oval(canvas, p, size, size * .7, tint, stroke: _ink, strokeWidth: .04);
  _oval(
    canvas,
    p - const Offset(.025, .04),
    .06,
    .044,
    const Color(0xfffff2d6),
  );
}

void _paintVeyrthSphereRing(
  Canvas canvas,
  LiteEnemy boss,
  double time,
  double animationLead,
) {
  final charge = (1 - (boss.windup - animationLead) / LiteRun.finalSphereWindup)
      .clamp(0.0, 1.0);
  final center = _offset(boss.position);
  final radius = LiteRun.finalSphereRingRadius * (.48 + .52 * charge);
  _oval(
    canvas,
    center,
    radius * 2,
    radius * 2,
    const Color(0x158f3b64),
    stroke: const Color(0xffac5878).withValues(alpha: .32 + .48 * charge),
    strokeWidth: .034,
  );
  for (var i = 0; i < LiteRun.finalSphereCount; i++) {
    final at = center + _offset(boss.sphereDirection(i)) * radius;
    _paintVeyrthSphere(canvas, at, .4 + .6 * charge, time * 17 + i);
  }
}

const _staffLightning = Color(0xffa7edfc);

void _paintStaffOrbit(Canvas canvas, Offset center, double time) {
  final phase = time * 5.2;
  for (final offset in [0.0, math.pi]) {
    final angle = phase + offset;
    final p = center + Offset(math.cos(angle) * .87, math.sin(angle) * .54);
    final tail =
        center +
        Offset(math.cos(angle - .58) * .87, math.sin(angle - .58) * .54);
    _inkSlash(canvas, tail, p, const Color(0xff486e89), .105);
    _oval(
      canvas,
      p,
      .18,
      .16,
      _staffLightning,
      stroke: _ink,
      strokeWidth: .035,
    );
  }
}

void _paintStaffDischarge(
  Canvas canvas,
  Offset source,
  Offset target,
  double time,
) {
  final delta = target - source;
  if (delta.distanceSquared < .01) return;
  final side = Offset(-delta.dy, delta.dx) / delta.distance;
  final zig = [
    source,
    source + delta * .28 + side * .15,
    source + delta * .46 - side * .12,
    source + delta * .68 + side * .10,
    target,
  ];
  _lines(canvas, zig, const Color(0xff497a9e), .104);
  _lines(canvas, zig, _staffLightning, .045);
  _oval(
    canvas,
    target,
    .23 + .05 * math.sin(time * 28),
    .17,
    const Color(0xffecfbff),
  );
}

void _paintVeyrthSphere(Canvas canvas, Offset p, double scale, double spin) {
  final ball = .38 * scale;
  const plum = Color(0xff3b1838);
  const rose = Color(0xffee9da3);
  final glint = Offset(math.cos(spin), math.sin(spin));
  _oval(canvas, p, ball * 1.55, ball * 1.55, const Color(0x64a64878));
  _oval(canvas, p, ball, ball, plum, stroke: rose, strokeWidth: .038 * scale);
  _oval(
    canvas,
    p + glint * (.083 * scale),
    .14 * scale,
    .12 * scale,
    const Color(0xffffd79e),
  );
}

void _enemyWarning(Canvas canvas, LiteEnemy enemy) {
  final at = _offset(enemy.position);
  final target = enemy.attackTarget;
  final plasmaRanged =
      enemy.kind == LiteEnemyKind.ragnoSaldatore ||
      enemy.kind == LiteEnemyKind.dronePostea;
  final ranged =
      enemy.kind == LiteEnemyKind.scostubandito ||
      enemy.kind == LiteEnemyKind.granScostumato ||
      plasmaRanged;
  final imminent = (1 - enemy.windup / .29).clamp(0.0, 1.0);
  if (ranged && target != null) {
    final end = _offset(target);
    final direction = end - at;
    final segments = (direction.distance / .55).ceil();
    for (var i = 0; i < segments; i++) {
      _lines(
        canvas,
        [
          at + direction * (i / segments),
          at + direction * ((i + .53) / segments),
        ],
        (plasmaRanged ? _plasma : _ember).withValues(
          alpha: .39 + imminent * .53,
        ),
        .029 + imminent * .035,
      );
    }
    if (imminent > .45 && direction.distanceSquared > .1) {
      final front = direction / direction.distance;
      final side = Offset(-front.dy, front.dx);
      _lines(
        canvas,
        [end - front * .35 + side * .20, end, end - front * .35 - side * .20],
        (plasmaRanged ? _plasma : _ember).withValues(alpha: imminent),
        .055,
      );
    }
  } else {
    final reach = 1.35 + enemy.radius;
    _oval(
      canvas,
      at,
      reach * 2,
      reach * 2,
      _ember.withValues(alpha: .07 + imminent * .13),
      stroke: _ember.withValues(alpha: .48 + imminent * .42),
      strokeWidth: .039 + imminent * .025,
    );
  }
}

class _HeroPreviewPaint extends CustomPainter {
  _HeroPreviewPaint(
    this.appearance,
    this.hero,
    this.weapon,
    this.showClone,
    this.gear,
    this.figure,
    this.heads,
  );

  final OculumLiteAppearance appearance;
  final LiteHero hero;
  final LiteWeapon weapon;
  final bool showClone;
  final ui.Image? gear;
  final ui.Image? figure;
  final ui.Image? heads;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scale = math.min(
      size.height / 4.05,
      size.width / (showClone ? 5.90 : 2.65),
    );
    final center = showClone ? .36 : .48;
    final baseline = size.height * .89;
    canvas.save();
    canvas.translate(size.width * center, baseline);
    canvas.scale(scale);
    final pigment = _heroLivery(hero, appearance.inkFinish);
    if (pigment != null) {
      canvas.saveLayer(const Rect.fromLTRB(-3, -4.5, 5, 1), pigment);
    }
    if (hero == LiteHero.ashley && figure != null) {
      _shadow(canvas, Offset.zero, .61, .24);
      _paintAshley(canvas, figure!, 0, gear, weapon, const Offset(1, 0));
      if (pigment != null) canvas.restore();
      canvas.restore();
      return;
    }
    if (figure case final atlas? when hero == LiteHero.brigantePet) {
      _shadow(canvas, Offset.zero, .61, .24);
      _briganteCel(canvas, atlas, 0, _briganteArmedHeight);
      if (pigment != null) canvas.restore();
      canvas.restore();
      return;
    }
    final authoredBow = _hasAuthoredBowPreview(hero, weapon, appearance);
    final authoredPyrelStaff =
        hero == LiteHero.pyrel && weapon == LiteWeapon.scettro;
    final body = hero == LiteHero.evasore && !authoredBow ? figure : null;
    final poses = hero == LiteHero.duplicatore ? figure : null;
    final smithUsesFists = hero == LiteHero.fabbro && weapon == LiteWeapon.guanti;
    final smithUsesBow = hero == LiteHero.fabbro && weapon == LiteWeapon.arco;
    final devilUsesBow = hero == LiteHero.diavolo && weapon == LiteWeapon.arco;
    final demonUsesBlades =
        hero == LiteHero.demoneMaggiore && weapon == LiteWeapon.doppieLame;
    if (showClone) {
      _actor(canvas, const Offset(2.15, -.03), .90, .90, () {
        _shadow(canvas, Offset.zero, .57, .23);
        _hero(
          canvas,
          appearance,
          weapon,
          1,
          hero: hero,
          clone: true,
          gearArt: gear,
          figureArt: body,
          poseArt: poses,
          heads: heads,
        );
      });
    }
    _shadow(canvas, Offset.zero, .61, .24);
    _paintInkFinish(canvas, Offset.zero, appearance.inkFinish, 0);
    _hero(
      canvas,
      appearance,
      weapon,
      0,
      hero: hero,
      playable: true,
      preparingAttack:
          (authoredBow || smithUsesBow || devilUsesBow) && figure != null,
      sprites: _HeroSprites(
        coreMotion: {
          if (authoredBow) _CoreHeroMotion.evasore: figure,
        },
        monsters:
            hero.sprite != null &&
                hero != LiteHero.sentinella &&
                hero != LiteHero.babyForestDemon
            ? figure
            : null,
        posteaGaits: hero == LiteHero.ragnoSaldatore ? figure : null,
        newActors: !authoredPyrelStaff && _newHeroRow(hero, false) != null
            ? figure
            : null,
        rosterMotion: authoredPyrelStaff ? figure : null,
        nightActors: _nightHeroRow(hero, false) != null ? figure : null,
        fauna: LiteAnimal.forHero(hero) != null ? figure : null,
        mechanical: hero == LiteHero.polloMeccanico
            ? {appearance.inkFinish: figure}
            : const {},
        solar:
            hero == LiteHero.guardianoSolare ||
                hero == LiteHero.aberrazioneSolare
            ? figure
            : null,
        solarGaits:
            hero == LiteHero.guardiaSolare || hero == LiteHero.eliteSolare
            ? figure
            : null,
        lusier: hero == LiteHero.lusierTre ? figure : null,
        smith: hero == LiteHero.fabbro && !smithUsesFists && !smithUsesBow
            ? figure
            : null,
        smithFists: smithUsesFists ? figure : null,
        smithBow: smithUsesBow ? figure : null,
        hires: hero == LiteHero.hires ? figure : null,
        devilGait: hero == LiteHero.diavolo && !devilUsesBow ? figure : null,
        devilBow: devilUsesBow ? figure : null,
        golemGait: hero == LiteHero.sentinella ? figure : null,
        demonGait: hero == LiteHero.demoneMaggiore && !demonUsesBlades
            ? figure
            : null,
        demonBlades: demonUsesBlades ? figure : null,
        lesserDemons:
            hero == LiteHero.demoneMinore || hero == LiteHero.demoneIntermedio
            ? figure
            : null,
        aerovyrGait: hero == LiteHero.aerovyr ? figure : null,
        pysciGait: hero == LiteHero.pysciwarden ? figure : null,
        funerysGait: hero == LiteHero.funerys ? figure : null,
        erratoMotion: LiteErrato.forHero(hero) == null ? null : figure,
        assassinMotion:
            hero == LiteHero.assassino &&
                !_assassinTacticalLook(appearance, weapon)
            ? figure
            : null,
        assassinTacticalMotion:
            hero == LiteHero.assassino &&
                _assassinTacticalLook(appearance, weapon)
            ? figure
            : null,
        bestiary: {
          if (hero.bodyOnly || _forestPosteaMotionArt.containsKey(hero.sprite))
            hero.sprite!: figure,
        },
        third: _thirdHeroSprite(hero) != null && hero != LiteHero.aerovyr
            ? figure
            : null,
        boss: hero == LiteHero.veyrth ? figure : null,
      ),
      gearArt: gear,
      figureArt: body,
      poseArt: poses,
      heads: heads,
    );
    if (pigment != null) canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HeroPreviewPaint oldDelegate) =>
      oldDelegate.appearance != appearance ||
      oldDelegate.hero != hero ||
      oldDelegate.weapon != weapon ||
      oldDelegate.gear != gear ||
      oldDelegate.figure != figure ||
      oldDelegate.heads != heads ||
      oldDelegate.showClone != showClone;
}

void _paintPosteaGuardInk(
  Canvas canvas,
  ui.Image atlas,
  LiteEnemy enemy, {
  required bool kicking,
}) {
  final elite = enemy.kind == LiteEnemyKind.guardiaElitePostea;
  final fallen = enemy.hp <= 0;
  final release = enemy.strikePose > 0;
  final pose = fallen
      ? 0
      : kicking || release && !elite
      ? 3
      : enemy.attackTarget != null || release
      ? 2
      : enemy.stride.speed > .12
      ? 1
      : 0;
  canvas.save();
  if (fallen) {
    canvas.translate(-.10, -.08);
    canvas.rotate(1.33);
    canvas.scale(.64);
  } else if (elite && release && !kicking) {
    // The fan keeps the aim cel and recoils around the planted feet.
    canvas.rotate(-.07 * (enemy.strikePose / .23).clamp(0.0, 1.0));
  }
  _paintEightCelInk(canvas, atlas, (elite ? 4 : 0) + pose, elite ? 2.30 : 2.20);
  canvas.restore();
}

// Keep the encounter readable while the ink atlas is still loading.
void _paintPosteaGuardPrototype(
  Canvas canvas,
  LiteEnemy enemy,
  double time, {
  required bool kicking,
}) {
  final elite = enemy.kind == LiteEnemyKind.guardiaElitePostea;
  final armour = elite ? const Color(0xff744b67) : const Color(0xff4a5164);
  final trim = elite ? const Color(0xffedb081) : const Color(0xffa4b9d1);
  final stance = kicking
      ? enemy.strikePose > 0 ? .19 : -.10
      : enemy.attacking ? .10 : 0.0;
  final stride = enemy.stride.speed > .2
      ? math.sin(time * 10) * .17
      : 0.0;
  final size = elite ? 1.21 : 1.0;
  canvas.save();
  canvas.scale(size);
  if (enemy.hp <= 0) {
    canvas.translate(-.10, -.08);
    canvas.rotate(1.33);
    canvas.scale(.64);
  }
  _lines(canvas, [
    const Offset(-.24, -.55), Offset(-.33 + stride, -.09),
  ], const Color(0xff202431), .21);
  _lines(canvas, [
    const Offset(.17, -.57), Offset(.28 - stride, -.09),
  ], const Color(0xff202431), .21);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(-.37 + stance, -1.30, .71, .78),
      const Radius.circular(.12),
    ),
    Paint()..color = armour,
  );
  _oval(canvas, Offset(stance, -1.49), .30, .24, const Color(0xff202431));
  _lines(canvas, [
    Offset(stance + .02, -1.48), Offset(stance + .25, -1.48),
  ], trim, .06);
  final aiming = enemy.attacking || enemy.strikePose > 0;
  final barrel = elite ? .78 : .62;
  final at = aiming ? -.99 : -.74;
  _lines(canvas, [
    Offset((kicking ? .14 : -.15) + stance, at),
    Offset(
      (kicking ? -.45 : barrel) + stance,
      at + (kicking ? -.12 : aiming ? 0 : .18),
    ),
  ], const Color(0xff171b27), elite ? .18 : .12);
  if (!kicking && enemy.strikePose > 0) {
    _oval(canvas, Offset(barrel + .15, at), .16, .08, trim);
  }
  canvas.restore();
}
