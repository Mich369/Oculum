import 'dart:collection';
import 'dart:math';

import 'oculum_lite_arena_tactics.dart';
import 'oculum_lite_tct_catalog.dart';
import 'oculum_lite_tct_match.dart';

part 'oculum_lite_tct_combat.dart';
part 'oculum_lite_tct_market.dart';
part 'oculum_lite_tct_companions.dart';
part 'oculum_lite_night.dart';
part 'oculum_lite_dust.dart';
part 'oculum_lite_conditions.dart';
part 'oculum_lite_mega_pollo.dart';
part 'oculum_lite_postea_boss_facing.dart';
part 'oculum_lite_postea_scientist.dart';
part 'oculum_lite_burst.dart';
part 'oculum_lite_goblin.dart';
part 'oculum_lite_rest_hub.dart';
part 'oculum_lite_stareyes.dart';
part 'oculum_lite_inventory_grid.dart';
part 'oculum_lite_quick_slots.dart';
part 'oculum_lite_lacrima.dart';
part 'oculum_lite_iride_healing.dart';
part 'oculum_lite_paid_market.dart';
part 'oculum_lite_bounty.dart';
part 'oculum_lite_fauna.dart';
part 'oculum_lite_mother_nature.dart';
part 'oculum_lite_solar.dart';
part 'oculum_lite_second_act.dart';
part 'oculum_lite_third_act.dart';
part 'oculum_lite_cloud_weather.dart';
part 'oculum_lite_sunken_crabs.dart';
part 'oculum_lite_secret_act.dart';
part 'oculum_lite_secret_roster.dart';
part 'oculum_lite_canonical_encounters.dart';
part 'oculum_lite_secret_maze.dart';
part 'oculum_lite_captured_followers.dart';
part 'oculum_lite_arena_events.dart';
part 'oculum_lite_expansion_arena.dart';
part 'oculum_lite_annex_arena.dart';
part 'oculum_lite_annex_roster.dart';
part 'oculum_lite_postea_organization.dart';
part 'oculum_lite_postea_guards.dart';
part 'oculum_lite_field_events.dart';
part 'oculum_lite_floor_map.dart';
part 'oculum_lite_floor_wings.dart';
part 'oculum_lite_floor_treasures.dart';
part 'oculum_lite_hidden_treasure.dart';
part 'oculum_lite_hires.dart';
part 'oculum_lite_secret_challenges.dart';
part 'oculum_lite_clown_hammer.dart';
part 'oculum_lite_eye_revival.dart';
part 'oculum_lite_treasure_buffs.dart';
part 'oculum_lite_ghosts.dart';
part 'oculum_lite_ghost_combat.dart';
part 'oculum_lite_ghost_possession.dart';
part 'oculum_lite_ghost_body.dart';
part 'oculum_lite_loose_rocks.dart';
part 'oculum_lite_stealth.dart';
part 'oculum_lite_enemy_memory.dart';
part 'oculum_lite_enemy_archive.dart';
part 'oculum_lite_enemy_attributes.dart';
part 'oculum_lite_enemy_tactics.dart';
part 'oculum_lite_enemy_dash.dart';
part 'oculum_lite_enemy_patrol.dart';
part 'oculum_lite_bushes.dart';
part 'oculum_lite_boss_rush.dart';
part 'oculum_lite_eye_symbols.dart';
part 'oculum_lite_assassin_stealth.dart';
part 'oculum_lite_alerts.dart';
part 'oculum_lite_assassin_combat.dart';
part 'oculum_lite_attributes.dart';
part 'oculum_lite_baghest.dart';
part 'oculum_lite_bandit_escape.dart';
part 'oculum_lite_chambers.dart';
part 'oculum_lite_boss_floor_skull.dart';
part 'oculum_lite_art_selection.dart';
part 'oculum_lite_grimoire.dart';
part 'oculum_lite_mirror_skills.dart';
part 'oculum_lite_coop_doppelganger.dart';
part 'oculum_lite_ember.dart';
part 'oculum_lite_ally_trade.dart';
part 'oculum_lite_middle_realm_creatures.dart';
part 'oculum_lite_mud_boar.dart';
part 'oculum_lite_patalpa.dart';
part 'oculum_lite_dash_crossings.dart';
part 'oculum_lite_milestones.dart';
part 'oculum_lite_aerovyr.dart';
part 'oculum_lite_weapon_art.dart';
part 'oculum_lite_staff_homing.dart';
part 'oculum_lite_fusion.dart';
part 'oculum_lite_five_flames.dart';
part 'oculum_lite_lusier_bunnys.dart';
part 'oculum_lite_vampire_pact.dart';
part 'oculum_lite_pets.dart';
part 'oculum_lite_rare_pet_vendor.dart';
part 'oculum_lite_brigante.dart';
part 'oculum_lite_brigante_trap_rescue.dart';
part 'oculum_lite_brigante_guard.dart';
part 'oculum_lite_brigante_dagger.dart';
part 'oculum_lite_pocket_watch.dart';
part 'oculum_lite_pet_combat.dart';
part 'oculum_lite_active_guard.dart';
part 'oculum_lite_wild_pets.dart';
part 'oculum_lite_fabbro.dart';
part 'oculum_lite_open_scene.dart';
part 'oculum_lite_idle_scenes.dart';
part 'oculum_lite_shadow_art.dart';
part 'oculum_lite_reysercth.dart';
part 'oculum_lite_frontier.dart';
part 'oculum_lite_bestiary_playables.dart';
part 'oculum_lite_bell_resonance.dart';
part 'oculum_lite_pustryth.dart';
part 'oculum_lite_solrel.dart';
part 'oculum_lite_desert_eye.dart';

enum LiteHero {
  evasore('Passo fantasma', 'Scatto intangibile più lungo.'),
  duplicatore(
    'Doppio richiamo',
    'Evoca fino a due copie d’inchiostro per 8 secondi.',
  ),
  ashley('Molla a fondo corsa', 'Pugno a molla potenziato fino a 5 metri.'),
  scostubandito(
    'Gran Scostumato',
    'Evoca il Gran Scostumato con il suo cannone.',
  ),
  granScostumato('Chiamata della banda', 'Evoca due Scostubanditi col fucile.'),
  dronePostea('Sovraccarico', 'Una scarica ad area danneggia e rallenta.'),
  sentinella('Bastione di pietra', 'Ottieni Scudo e respingi i nemici vicini.'),
  babyForestDemon(
    'Ruggito della radura',
    'Travolgi chi si trova davanti a te.',
  ),
  curatorePeste(
    'Forma corvina',
    'Diventi gigante, raddoppi la Vita massima e respingi i nemici colpiti.',
  ),
  pyrel(
    'Corona di braci',
    'Tre palle di fuoco rimbalzano in direzioni diverse.',
  ),
  lithra('Faglia tripla', 'Tre strisce di roccia spezzano il terreno.'),
  luce('Sentenza solare', 'Luce ad area, respinta e Scudo.'),
  ombra('Velo d’ombra', 'Scatto intangibile e 3 secondi di protezione.'),
  veyrth('Costellazione cava', 'Scaglia una corona di sfere.'),
  doppelganger(
    'Istinto della copia',
    'Ripeti il colpo della creatura che hai copiato, potenziato.',
  ),
  cavaliereLunare(
    'Guardiano Lunare',
    'Evoca un Guardiano che scaglia lontano i nemici.',
  ),
  slimeBlu(
    'Marea affamata',
    'Inizia ad assorbire con una presa rinforzata e ottieni Scudo.',
  ),
  vampiro(
    'Sangue antico',
    'Raddoppia Vita massima, velocità e Danni e aumenta la respinta.',
  ),
  reGoblin('Corte dei goblin', 'Evoca due coltelli e un goblin fangoso.'),
  pollo(
    'Uova a orologeria',
    'Spara tre uova alle tue spalle. Esplodono all’impatto o 0,9 s dopo essersi fermate.',
  ),
  raganella(
    'Re dello stagno',
    'Rimbalza in avanti e spazza i nemici al punto di arrivo.',
  ),
  pipistrello(
    'Uno stormo solo',
    'Passa intangibile fra i nemici con un’onda di ultrasuoni.',
  ),
  guardiaSolare(
    'Passo di presidio',
    'Scatta sotto lo scudo e colpisce in avanti.',
  ),
  eliteSolare('Raggio del sigillo', 'Libera un lungo raggio dorato.'),
  guardianoSolare(
    'Mazza d’oro',
    'Materializza la mazza d’oro e potenzia i Danni per 4–7 secondi.',
  ),
  aberrazioneSolare(
    'Mantello d’oro',
    'Stringe le placche. Ottieni Scudo e riduci del 45% i Danni subiti.',
  ),
  demoneMinore('Balzo di cenere', 'Scatta e artiglia a distanza ravvicinata.'),
  demoneIntermedio(
    'Forgia sotto pelle',
    'Scatena uno sbalzo di magma e respinge i nemici.',
  ),
  demoneMaggiore(
    'Sigillo del Prediletto',
    'Attraversa la distanza e apre un sigillo al suolo.',
  ),
  diavolo(
    'Patto delle Cinque Fiamme',
    'Lancia cinque fiamme a inseguimento che esplodono ed evoca tre Minori e un Intermedio finché sei in vita.',
  ),
  polloMeccanico(
    'Uova di Postea',
    'Lancia tre uova runiche più lontano, con esplosioni più forti e ampie.',
  ),
  vesanybel(
    'Rintocco cieco',
    'Un rintocco ad area travolge e allontana i nemici.',
  ),
  aerovyr('Ventaglio del Cumulonembo', 'Cinque sfere di tempesta divergenti.'),
  vedettaEiva(
    'Passo tra le maree',
    'Scatta e apre un varco con un ampio colpo di picca.',
  ),
  ragnoSaldatore(
    'Raggio al plasma',
    'Scarica un impulso al plasma lungo la linea del bersaglio.',
  ),
  rasvyr(
    'Morsa di Rasvyr',
    'Apri le chele e respingi i nemici nel raggio della morsa.',
  ),
  lupoDiVaitern(
    'Ululato di Vaitern',
    'Le due falci lunari seguono il suo ululato.',
  ),
  pysciwarden(
    'Canalstryke · Piena',
    'Apre tre scie d’Eiva in direzioni diverse.',
  ),
  lusierTre('Custodia di Lusier', 'Esplode la carta solare e riceve Scudo.'),
  fabbro(
    'Armeria vivente',
    'Evoca fino a 20 armi da 7 Vita. Colpiscono forte e sono intangibili nei primi 2 secondi. Non si curano e non si rialzano.',
  ),
  gablyn(
    'Aguglie di cava',
    'Avanzi con uno scatto breve e dai una stoccata a ventaglio che respinge.',
  ),
  funerys(
    'Corteo di cenere',
    'Raduni i nemici davanti a te in un grande sudario che rallenta e danneggia.',
  ),
  moscaCampana(
    'Rintocco delle due campane',
    'Diffondi un rintocco che danneggia e stordisce i nemici in cerchio. Boss ed Elité si riprendono prima.',
  ),
  armadilloCorazzato(
    'Carapace in corsa',
    'Ti chiudi a palla e rotoli protetto. Speroni i nemici e ricevi Scudo.',
  ),
  assassino(
    'Croce di mezzelune',
    'Incrocia i tagli attorno a te e lascia due copie che schivano e contrattaccano.',
  ),
  scostubanditoErrato(
    'Lama spirituale',
    'Sostituisce lo scudo con un dardo spirituale e un fendente.',
  ),
  scostubanditoVeteranoErrato(
    'Doppia magia spirituale',
    'Mantiene lo scudo mentre combina spada e bastone.',
  ),
  solrel(
    'Corona del Terzo Sole',
    'Lanci tre ventagli di dischi. Il terzo segno dello stesso Osservatore immobilizza il bersaglio.',
  ),
  pustryth(
    'Sudario putrido',
    'Lanci tre trefoli di miasma. I trefoli feriscono all’impatto e lasciano ragnatele che rallentano i nemici.',
  ),
  brigantePet(
    'Spadone dell’Ombra domata',
    'Colpisce il suolo a due mani. Per 30 s infligge +25% Danni e cammina e corre al 95% della velocità. Ogni 3 s libera quattro fiamme d’indaco. All’impatto ciascuna rimbalza in due scintille da metà danno.',
  ),
  hires(
    'Terremoto Luminiano',
    'Spezza il terreno intorno a te. La luce rischiara trappole, passaggi e dettagli nascosti entro 6 m.',
  );

  const LiteHero(this.openName, this.openDescription);

  final String openName;
  final String openDescription;

  LiteWeapon? get fixedWeapon => switch (this) {
    scostubandito => LiteWeapon.fucileScostubandito,
    scostubanditoErrato || scostubanditoVeteranoErrato => LiteWeapon.spadaScudo,
    granScostumato => LiteWeapon.carabinaImpulsi,
    dronePostea => LiteWeapon.balestraRunica,
    sentinella => LiteWeapon.spadaScudo,
    babyForestDemon => LiteWeapon.guanti,
    curatorePeste || pyrel || veyrth => LiteWeapon.scettro,
    lithra || doppelganger => LiteWeapon.guanti,
    luce => LiteWeapon.piccaOssidiana,
    ombra || assassino => LiteWeapon.doppieLame,
    cavaliereLunare ||
    reGoblin ||
    guardiaSolare ||
    eliteSolare => LiteWeapon.spadaScudo,
    guardianoSolare => LiteWeapon.arco,
    aberrazioneSolare || demoneMinore => LiteWeapon.guanti,
    demoneIntermedio => LiteWeapon.falceRunica,
    demoneMaggiore => LiteWeapon.doppieLame,
    diavolo || aerovyr => LiteWeapon.scettro,
    vesanybel => LiteWeapon.falceRunica,
    vedettaEiva => LiteWeapon.piccaOssidiana,
    slimeBlu ||
    vampiro ||
    pollo ||
    polloMeccanico ||
    raganella ||
    pipistrello => LiteWeapon.guanti,
    ragnoSaldatore => LiteWeapon.balestraRunica,
    rasvyr => LiteWeapon.guanti,
    lupoDiVaitern => LiteWeapon.guanti,
    pysciwarden => LiteWeapon.piccaOssidiana,
    lusierTre => LiteWeapon.spadaScudo,
    fabbro => LiteWeapon.martelloForgia,
    brigantePet => LiteWeapon.spadoneBrigante,
    hires => LiteWeapon.spadoneHires,
    gablyn => LiteWeapon.beccoCaverna,
    funerys => LiteWeapon.falceFunerys,
    moscaCampana ||
    armadilloCorazzato ||
    solrel ||
    pustryth => LiteWeapon.armamentoNaturale,
    _ => null,
  };
  String get talentName => switch (this) {
    evasore => 'Schivata',
    duplicatore => 'Duplica',
    ashley => 'Pugno a molla',
    scostubandito => 'Pugno',
    granScostumato => 'Colpo di cannone',
    dronePostea => 'Scarica',
    sentinella => 'Colpo di pietra',
    babyForestDemon => 'Zampata',
    curatorePeste => 'Evoca scheletri',
    pyrel => 'Palla di fuoco rimbalzante',
    lithra => 'Faglia di roccia',
    luce => 'Lancia solare',
    ombra => 'Passo d’ombra',
    veyrth => 'Sfera cava',
    doppelganger => 'Copia un nemico',
    cavaliereLunare => 'Chiama le due Guardie Lunari',
    slimeBlu => 'Assorbimento',
    vampiro => 'Forma pipistrello',
    reGoblin => 'Colpo stordente',
    pollo => 'Uova a orologeria',
    polloMeccanico => 'Uova esplosive di Postea',
    raganella => 'Linguata lunga',
    pipistrello => 'Ultrasuono',
    guardiaSolare => 'Bagliore molesto',
    eliteSolare => 'Guardia delle placche',
    guardianoSolare => 'Due frecce d’oro',
    aberrazioneSolare => 'Spalla di marmo',
    demoneMinore => 'Graffio fulmineo',
    demoneIntermedio => 'Faglia di magma',
    demoneMaggiore => 'Sigillo rapido',
    diavolo => 'Fuoco del patto',
    vesanybel => 'Rintocco protetto',
    aerovyr => 'Sfere gemelle',
    vedettaEiva => 'Stoccata di marea',
    ragnoSaldatore => 'Saldatura a coda',
    rasvyr => 'La chela di Rasvyr',
    lupoDiVaitern => 'Balzo del Lupo Lunare',
    pysciwarden => 'Canalstryke',
    lusierTre => 'Carta esplosiva',
    fabbro => 'Frattura della forgia',
    brigantePet => 'Fendente e pistola · Carica in Open',
    hires => 'Esplosione a distanza',
    gablyn => 'Finta della Cava',
    funerys => 'Stretta del Sepolcro',
    moscaCampana => 'Rintocco di Bronzo',
    solrel => 'Sguardo Solare · tre dischi',
    armadilloCorazzato => 'Speronamento Corazzato',
    pustryth => 'Tela di miasma',
    assassino => 'Taglio radente',
    scostubanditoErrato || scostubanditoVeteranoErrato => 'Scudo spirituale',
  };
  LiteEnemyKind? get sprite => switch (this) {
    scostubandito => LiteEnemyKind.scostubandito,
    granScostumato => LiteEnemyKind.granScostumato,
    dronePostea => LiteEnemyKind.dronePostea,
    sentinella => LiteEnemyKind.costrutto,
    babyForestDemon => LiteEnemyKind.babyForestDemon,
    vesanybel => LiteEnemyKind.vesanybel,
    aerovyr => LiteEnemyKind.aerovyr,
    ragnoSaldatore => LiteEnemyKind.ragnoSaldatore,
    rasvyr => LiteEnemyKind.rasvyr,
    lupoDiVaitern => LiteEnemyKind.lupoLunare,
    pysciwarden => LiteEnemyKind.thalvyr,
    lusierTre => LiteEnemyKind.eliteSolare,
    gablyn => LiteEnemyKind.gablyn,
    funerys => LiteEnemyKind.funerys,
    moscaCampana => LiteEnemyKind.moscaCampana,
    solrel => LiteEnemyKind.solrel,
    armadilloCorazzato => LiteEnemyKind.armadilloCorazzato,
    pustryth => LiteEnemyKind.pustryth,
    _ => null,
  };
  String? get unlockHint => switch (this) {
    scostubandito => 'Porta la Vedetta viva oltre il Forest Demon adulto.',
    granScostumato => 'Sconfiggi Veyrth come Scostubandito.',
    dronePostea => 'Completa una missione di scorta del Drone di Postea.',
    sentinella => 'Completa una missione di scorta della Sentinella di Pietra.',
    babyForestDemon => 'Completa una missione di scorta del Baby Forest Demon.',
    luce => 'Sconfiggi La tua Luce al piano 3.',
    ombra => 'Sconfiggi La tua Ombra al piano 9.',
    veyrth => 'Sconfiggi Veyrth al piano 23.',
    cavaliereLunare => 'Completa la campagna in Facile o superiore.',
    slimeBlu => 'Abbatti dieci Slime nelle tue run.',
    vampiro => 'Apri la bara, fatti liberare da un alleato oppure accetta il patto del Vampiro per il 35% della Vita massima.',
    reGoblin => 'Sconfiggi il Re Goblin nel Campo goblin segreto.',
    pollo => 'Lascia tre stanze senza ferirne la fauna.',
    polloMeccanico => 'Dopo aver sbloccato il Pollo di Brace, resta fermo dieci secondi in mezzo a tre polli senza aver mai ferito la fauna nella run.',
    raganella => 'Lascia quattro stanze senza ferirne la fauna, fra cui una con una raganella.',
    pipistrello => 'Lascia cinque stanze senza ferirne la fauna, fra cui una con un pipistrello.',
    doppelganger => 'Ottieni una Muta alla morte mentre giochi con un animale.',
    guardiaSolare => 'Supera il primo cortile del dungeon solare.',
    eliteSolare => 'Supera la penultima sala del dungeon solare.',
    guardianoSolare => 'Sconfiggi il Guardiano Solare.',
    aberrazioneSolare =>
      'Supera il dungeon solare dopo aver abbattuto l’Aberrazione.',
    demoneMinore => 'Supera la prima sala di Inferno nell’Atto II.',
    demoneIntermedio => 'Supera la seconda sala di Inferno nell’Atto II.',
    demoneMaggiore => 'Supera la terza sala di Inferno nell’Atto II.',
    diavolo => 'Spezza il patto nell’ultima sala di Inferno.',
    vesanybel => 'Sconfiggi Vesanybel nella Cripta della Campana Cieca.',
    aerovyr => 'Sconfiggi Aerovyr e completa l’Atto III.',
    vedettaEiva => 'Libera gli Altari di bassa marea nell’Atto III.',
    ragnoSaldatore => 'Supera 5 piani a Molto facile.',
    rasvyr => 'Supera 5 piani a Facile.',
    lupoDiVaitern => 'Supera 5 piani a Medio.',
    pysciwarden => 'Supera 5 piani a Difficile.',
    lusierTre => 'Supera 5 piani a Oculum.',
    fabbro => 'Porta una qualsiasi arma a Tempra 3 al Ristoro.',
    brigantePet => 'Compra il pet raro dalla Brigante in un Ristoro.',
    hires => 'Completa l’Arena del Deposito del fango.',
    gablyn => 'Dai il colpo di grazia a un Gablyn nelle caverne.',
    funerys =>
      'Dai il colpo di grazia a una Funerys nella Cripta della Campana Cieca.',
    moscaCampana => 'Dai il colpo di grazia a una Mosca Campana in Foresta.',
    solrel =>
      'Dai il colpo di grazia a Solrel nel primo cortile del Dungeon Solare.',
    pustryth => 'Dai il colpo di grazia a Pustryth nel Regno Sotterraneo.',
    armadilloCorazzato =>
      'Dai il colpo di grazia a un Armadillo Corazzato in Foresta.',
    scostubanditoErrato =>
      'Incontra lo Scostubandito errato durante la fuga dalla palizzata.',
    scostubanditoVeteranoErrato =>
      'Incontra lo Scostubandito veterano dell’errato durante la fuga.',
    assassino => 'Fino al piano 3 abbatti in silenzio almeno un nemico per piano valido. Le stanze d’imboscata sono escluse.',
    _ => null,
  };

  bool get solar =>
      this == lusierTre ||
      this == solrel ||
      (index >= guardiaSolare.index && index <= aberrazioneSolare.index);
  bool get lunar => this == cavaliereLunare || this == lupoDiVaitern;
  bool get infernal => switch (this) {
    demoneMinore || demoneIntermedio || demoneMaggiore || diavolo => true,
    _ => false,
  };

  bool get specialTalent =>
      this == LiteHero.scostubanditoErrato ||
      this == LiteHero.scostubanditoVeteranoErrato ||
      sprite != null ||
      this == curatorePeste ||
      index >= pyrel.index;

  LiteWeapon startingWeapon(
    LiteWeapon choice, {
    bool assassinTactical = false,
  }) {
    if (this == assassino && assassinTactical) {
      return LiteWeapon.pistolaRicognitore;
    }
    return fixedWeapon ??
        (choice == LiteWeapon.pistolaRicognitore ? LiteWeapon.arco : choice);
  }
}

enum LitePermanentUpgrade {
  vita('Vita', 5),
  danni('Danni base', 1),
  oculum('Oculum', 1),
  portata('Portata delle armi', 5),
  richiamo('Attrazione Obser', 75),
  passoCompagno('Velocità compagni', 5),
  scudo('Scudo iniziale', 4),
  resistenza('Resistenza del blocco', 10);

  const LitePermanentUpgrade(this.label, this.points);
  final String label;
  final int points;
  static const maxRank = 2;

  String get bonusPerRank => switch (this) {
    vita => '+$points Vita massima',
    danni => '+$points Danni base',
    oculum => '+$points Oculum massimo',
    portata => '+$points% portata delle armi',
    richiamo => '+0,75 m di attrazione Obser',
    passoCompagno => '+$points% movimento e ritmo dei compagni',
    scudo => '+$points Scudo a ogni piano',
    resistenza => '+$points capacità del blocco',
  };

  static Map<LitePermanentUpgrade, int> read(Object? value) {
    if (value is! Map) return const {};
    return {
      for (final upgrade in values)
        if (value[upgrade.name] case final int rank when rank > 0)
          upgrade: min(rank, maxRank),
    };
  }

  static Map<String, int> encode(Map<LitePermanentUpgrade, int> ranks) =>
      ranks.map((upgrade, rank) => MapEntry(upgrade.name, rank));
}

enum LiteWeapon {
  boomerang('Boomerang in legno', 5, 8, .55),
  spadaScudo('Spada e scudo', 6, 2.9, .42),
  guanti('Guanti d’arme giganti', 10, 2.4, .82),
  arco('Arco', 3, 10, .46),
  scettro('Scettro magico', 0, 12, .5),
  falceRunica('Falce runica', 7, 3.4, .86, isPostea: true),
  doppieLame('Doppie lame', 4, 1.9, .45, isPostea: true),
  carabinaImpulsi('Carabina a impulsi', 8, 13, .94, isPostea: true),
  piccaOssidiana('Picca d’ossidiana', 9, 4.3, .73),
  balestraRunica('Balestra runica', 12, 11, 1.24),
  fucileScostubandito('Fucile Scostubandito', 5, 12, .68),
  chakram('Chakram d’Iridio', 9, 9, .32),
  cheleRasvyr._variant('Chele di Rasvyr', 9, 2.85, .72, guanti),
  piccaVaitern._variant('Picca di Vaitern', 8, 5.25, .78, piccaOssidiana),
  vergaCorvina._variant('Verga corvina', 2, 10, .37, scettro),
  orbita1._canon(
    'Lama Orbita · Acqua',
    6,
    boomerang,
    LiteRelicFamily.orbita,
    1,
  ),
  orbita2._canon(
    'Lama Orbita · Metallo',
    6,
    boomerang,
    LiteRelicFamily.orbita,
    2,
  ),
  orbita3._canon(
    'Lama Orbita · Vento',
    7,
    boomerang,
    LiteRelicFamily.orbita,
    3,
  ),
  orbita4._canon(
    'Lama Orbita · Triplice',
    7,
    boomerang,
    LiteRelicFamily.orbita,
    4,
  ),
  orbita5._canon(
    'Lama Orbita · Custodia',
    8,
    boomerang,
    LiteRelicFamily.orbita,
    5,
  ),
  terramaul1._canon(
    'Terramaul · Scisto',
    10,
    guanti,
    LiteRelicFamily.terramaul,
    1,
  ),
  terramaul2._canon(
    'Terramaul · Pietra',
    10,
    guanti,
    LiteRelicFamily.terramaul,
    2,
  ),
  terramaul3._canon(
    'Terramaul · Faglia',
    11,
    guanti,
    LiteRelicFamily.terramaul,
    3,
  ),
  terramaul4._canon(
    'Terramaul · Frattura',
    11,
    guanti,
    LiteRelicFamily.terramaul,
    4,
  ),
  terramaul5._canon(
    'Terramaul · Cataclisma',
    12,
    guanti,
    LiteRelicFamily.terramaul,
    5,
  ),
  segugio1._canon(
    'Chakram al Plasma Segugio · Traccia',
    9,
    chakram,
    LiteRelicFamily.segugio,
    1,
  ),
  segugio2._canon(
    'Chakram al Plasma Segugio · Caccia',
    9,
    chakram,
    LiteRelicFamily.segugio,
    2,
  ),
  segugio3._canon(
    'Chakram al Plasma Segugio · Ritorno',
    10,
    chakram,
    LiteRelicFamily.segugio,
    3,
  ),
  segugio4._canon(
    'Chakram al Plasma Segugio · Orbita',
    10,
    chakram,
    LiteRelicFamily.segugio,
    4,
  ),
  segugio5._canon(
    'Chakram al Plasma Segugio · Morsa',
    11,
    chakram,
    LiteRelicFamily.segugio,
    5,
  ),
  canna1._canon(
    'Lancia di canna · Canale',
    8,
    piccaOssidiana,
    LiteRelicFamily.canna,
    1,
  ),
  canna2._canon(
    'Lancia di canna · Eiva',
    8,
    piccaOssidiana,
    LiteRelicFamily.canna,
    2,
  ),
  canna3._canon(
    'Lancia di canna · Corrente',
    9,
    piccaOssidiana,
    LiteRelicFamily.canna,
    3,
  ),
  canna4._canon(
    'Lancia di canna · Cateratta',
    9,
    piccaOssidiana,
    LiteRelicFamily.canna,
    4,
  ),
  canna5._canon(
    'Lancia di canna · Piena',
    10,
    piccaOssidiana,
    LiteRelicFamily.canna,
    5,
  ),
  spadaLusier1._canon(
    'Spada sacra di Lusier III · Sigillo',
    7,
    spadaScudo,
    LiteRelicFamily.spadaLusier,
    1,
  ),
  spadaLusier2._canon(
    'Spada sacra di Lusier III · Seta d’oro',
    7,
    spadaScudo,
    LiteRelicFamily.spadaLusier,
    2,
  ),
  spadaLusier3._canon(
    'Spada sacra di Lusier III · Carta',
    8,
    spadaScudo,
    LiteRelicFamily.spadaLusier,
    3,
  ),
  spadaLusier4._canon(
    'Spada sacra di Lusier III · Custodia',
    8,
    spadaScudo,
    LiteRelicFamily.spadaLusier,
    4,
  ),
  spadaLusier5._canon(
    'Spada sacra di Lusier III · Corona',
    9,
    spadaScudo,
    LiteRelicFamily.spadaLusier,
    5,
  ),
  mazzaGuardiano1._canon(
    'Mazza d’oro · Oro',
    11,
    guanti,
    LiteRelicFamily.mazzaGuardiano,
    1,
  ),
  mazzaGuardiano2._canon(
    'Mazza d’oro · Placche',
    11,
    guanti,
    LiteRelicFamily.mazzaGuardiano,
    2,
  ),
  mazzaGuardiano3._canon(
    'Mazza d’oro · Presidio',
    12,
    guanti,
    LiteRelicFamily.mazzaGuardiano,
    3,
  ),
  mazzaGuardiano4._canon(
    'Mazza d’oro · Bagliore',
    12,
    guanti,
    LiteRelicFamily.mazzaGuardiano,
    4,
  ),
  mazzaGuardiano5._canon(
    'Mazza d’oro · Guardiano',
    13,
    guanti,
    LiteRelicFamily.mazzaGuardiano,
    5,
  ),
  martelloForgia._variant('Martello della forgia', 12, 3.25, .78, guanti),
  beccoCaverna._variant('Becco della Caverna', 9, 4.6, .69, piccaOssidiana),
  falceFunerys._variant('Falce di Funerys', 8, 3.65, .78, falceRunica),
  bobinaPostea._variant('Bobina di Postea', 3, 10, .57, scettro),
  armamentoNaturale._variant('Armamento naturale', 0, 2.3, .53, guanti),
  spadoneBrigante._variant(
    'Spadone della Brigante',
    13,
    4.15,
    .74,
    falceRunica,
  ),
  pistolaRicognitore('Pistola del ricognitore', 5, 7.8, .57),
  stareyes('Spada Stareyes', 12, 3.2, .54),
  spadoneHires._variant('Spadone di Hires', 9, 3.35, .68, falceRunica);

  const LiteWeapon(
    this.label,
    this.damageBonus,
    this._range,
    this._cooldown, {
    this.isPostea = false,
  }) : _base = null,
       relicFamily = null,
       form = 0;

  const LiteWeapon._variant(
    this.label,
    this.damageBonus,
    this._range,
    this._cooldown,
    this._base,
  ) : isPostea = false,
      relicFamily = null,
      form = 0;

  const LiteWeapon._canon(
    this.label,
    this.damageBonus,
    this._base,
    this.relicFamily,
    this.form,
  ) : _range = 0,
      _cooldown = 0,
      isPostea = false;

  final String label;
  final int damageBonus;
  final double _range;
  final double _cooldown;
  final bool isPostea;
  final LiteWeapon? _base;
  final LiteRelicFamily? relicFamily;
  final int form;

  LiteWeapon get moveset => _base ?? this;
  bool get isMilestone => relicFamily != null;
  double get range => _range > 0 ? _range : moveset._range;
  double get cooldown => _cooldown > 0 ? _cooldown : moveset._cooldown;

  static const starters = [boomerang, spadaScudo, guanti, arco, scettro];
  static const scytheReturnRange = 6.3;
  bool get returns =>
      this != spadoneHires &&
      (moveset == boomerang || moveset == falceRunica || moveset == chakram);
  LiteWeapon? get _thrownRelic => switch (relicFamily) {
    LiteRelicFamily.orbita || LiteRelicFamily.segugio => this,
    _ => null,
  };
  static final _thrownRelicsByName = {
    for (final item in values)
      if (item._thrownRelic != null) item.name: item,
  };
  bool get isBossLoot => this == piccaOssidiana || this == balestraRunica;
  double get chargeSeconds => switch (moveset) {
    guanti => .32,
    carabinaImpulsi => .43,
    piccaOssidiana => .20,
    balestraRunica => .29,
    _ => 0,
  };
  double get thrustArc => moveset == piccaOssidiana ? .87 : .38;
}

enum LiteDifficulty {
  moltoFacile('Molto facile', .65, 3, 1.05, 1.05),
  facile('Facile', .82, 1, 1.15, 1.10),
  medio('Medio', 1, 0, 1.30, 1.20),
  difficile('Difficile', 1.2, 0, 1.50, 1.35),
  oculum('Oculum', 1.45, 0, 1.75, 1.50);

  const LiteDifficulty(
    this.label,
    this.enemyStrength,
    this.revives,
    this._enemyAttackPower,
    this._enemyAttackFrequency,
  );
  final String label;
  final double enemyStrength;
  final int revives;
  final double _enemyAttackPower, _enemyAttackFrequency;

  double _attackRecovery(
    double recovery,
    double windup, {
    double responseScale = 1,
  }) {
    // Take the time gained on the whole cycle out of recovery. The warning
    // and at least .45 seconds after the hit remain available to react.
    final cycle = (windup + recovery) / _enemyAttackFrequency;
    return max(.45, (cycle - windup) * responseScale);
  }

  int get _bossShieldPerFloor => switch (this) {
    moltoFacile || facile => 60,
    medio => 70,
    difficile => 80,
    oculum => 90,
  };

  double get partyLifeStep => switch (this) {
    moltoFacile => .01,
    facile => .03,
    medio => .06,
    difficile => .09,
    oculum => .12,
  };

  // Simulation seconds after a hit to Life. A fully shielded hit grants half.
  double get _campaignLifeHitSeconds => switch (this) {
    moltoFacile => 1.80,
    facile => 1.65,
    medio => 1.45,
    difficile => 1.10,
    oculum => .70,
  };

  ({double rest, double dropScale, double dropChance}) get _genericRecovery =>
      switch (this) {
        moltoFacile => (rest: .48, dropScale: .95, dropChance: .24),
        facile => (rest: .44, dropScale: .85, dropChance: .19),
        medio => (rest: .38, dropScale: .70, dropChance: .14),
        difficile => (rest: .30, dropScale: .55, dropChance: .09),
        oculum => (rest: .24, dropScale: .40, dropChance: .05),
      };
}

enum LiteBiome {
  campo('Campo Scostubanditi'),
  foresta('Foresta Elementale'),
  dungeon('Regno Sotterraneo'),
  postea('Postea · Fonderie runiche'),
  deserto('Deserto Divoratore'),
  orea('Orea Zalira');

  const LiteBiome(this.label);
  final String label;
  static const legacy = [campo, foresta, dungeon, postea];

  static LiteBiome startingZone(int seed) => switch (seed) {
    251 => campo,
    72241 => postea,
    41119 => deserto,
    60803 => orea,
    _ => offers(seed).first,
  };

  static List<LiteBiome> offers(
    int seed, {
    LiteBiome? include,
    LiteBiome? avoid,
  }) {
    final random = _LiteRandom(seed)
      ..nextDouble()
      ..nextDouble();
    final options = values
        .where((place) => place != include && place != avoid)
        .toList();
    for (var i = options.length - 1; i > 0; i--) {
      final j = random.nextInt(i + 1);
      final swap = options[i];
      options[i] = options[j];
      options[j] = swap;
    }
    return List.unmodifiable([
      if (include != null) include,
      ...options.take(include == null ? 3 : 2),
    ]);
  }
}

enum LiteEncounter { ordinary, elite, miniBoss, boss, finalBoss }

enum LiteArchonAttack {
  impact('Frattura', 1.35, 2.85, 30),
  fault('Spaccatura', 1.12, .9, 34),
  crown('Corona spezzata', 1.20, .43, 26);

  const LiteArchonAttack(this.label, this.windup, this.radius, this.damage);
  final String label;
  final double windup;
  final double radius;
  final double damage;
}

enum LitePowerUp {
  lama('Lama vorace', 'Danni delle armi', [.12, .28, .65]),
  prisma('Prisma spezzato', 'Danni di Art e pergamene', [.18, .42, .90]),
  cuore('Cuore runico', 'Vita massima e Scudo iniziale', [10, 25, 55]),
  passo('Passo di tempesta', 'Movimento e distanza della schivata', [
    .08,
    .19,
    .38,
  ]),
  condotto('Condotto dell’Iride', 'Oculum rigenerato al secondo', [
    .30,
    .75,
    2.4,
  ]),
  braci('Braci d’impatto', 'Danni ad area nei Clash', [5, 10, 20]),
  riflusso('Riflusso d’Oculum', 'Scudo ottenuto usando l’Open', [5, 10, 22]),
  risonanza('Risonanza d’ombra', 'Recupero degli attacchi dopo l’Open', [
    .18,
    .32,
    .50,
  ]),
  occhioLungo('Occhio lungo', 'Portata delle armi', [.08, .18, .35]),
  irideVorace('Iride vorace', 'Raggio di attrazione Obser', [1.25, 2.75, 4.50]),
  legameVigile('Legame vigile', 'Movimento e ritmo dei compagni', [
    .10,
    .22,
    .40,
  ]),
  pelleRunica('Pelle runica', 'Scudo a ogni piano', [5, 12, 25]),
  ferroVivo('Ferro vivo', 'Capacità del blocco', [12, 30, 65]),
  schegge('Sigillo delle schegge', 'Onda runica dai ripari', [7, 15, 30]),
  rintocco('Rintocco della Campana', 'Stordimento su colpo diretto', [
    .10,
    .17,
    .25,
  ]);

  const LitePowerUp(this.label, this.effect, this.valuesByRank);
  final String label;
  final String effect;
  final List<double> valuesByRank;
  static const maxRank = 3;
  bool get shared =>
      this == braci ||
      this == riflusso ||
      this == risonanza ||
      this == occhioLungo ||
      this == irideVorace ||
      this == legameVigile ||
      this == pelleRunica ||
      this == ferroVivo ||
      this == schegge ||
      this == rintocco;

  double valueAt(int rank) =>
      rank <= 0 ? 0 : valuesByRank[rank.clamp(1, maxRank) - 1];

  String descriptionAt(int rank, {LiteHero? hero}) {
    final value = valueAt(rank);
    return switch (this) {
      cuore =>
        '+${value.round()} Vita massima e +${(value / 3).ceil()} Scudo '
            'a ogni nuovo piano',
      condotto =>
        '+${value.toStringAsFixed(2).replaceFirst('.', ',')} Oculum/s',
      braci =>
        '+${value.round()} Danni ai nemici entro 2 m da un Clash di proiettili'
            '${hero == null || hero == LiteHero.pyrel ? ' · Per Pyrel: +${LiteEmberSentinel.braciBurnBonus(rank)} punti percentuali alla probabilità di Ustione' : ''}',
      riflusso => '+${value.round()} Scudo quando attivi la tua Open',
      risonanza =>
        '−${(value * 100).round()}% recupero degli attacchi per 4 s dopo l’Open',
      irideVorace =>
        '+${value.toStringAsFixed(2).replaceFirst('.', ',')} m di attrazione Obser',
      pelleRunica => '+${value.round()} Scudo subito e a ogni nuovo piano',
      ferroVivo => '+${value.round()} capacità del blocco con F',
      schegge => '${value.round()} Danni entro 2,6 m quando infrangi un riparo',
      rintocco =>
        hero == null
            ? '${LiteHeroTier.s.bellChance(rank)}–${LiteHeroTier.c.bellChance(rank)}% '
                  'di stordire con un colpo diretto, in base al personaggio'
            : '${hero.bellChance(rank)}% di stordire con un colpo diretto. '
                  'Élite e boss si riprendono prima.',
      _ => '+${(value * 100).round()}% · $effect',
    };
  }
}

enum LiteFloorLayout {
  standard(''),
  traversata('Passaggi incrociati'),
  cerchio('Anello dei ripari'),
  montaggio('Linea di montaggio');

  const LiteFloorLayout(this.label);
  final String label;
}

enum LiteArenaTrial {
  battuta('Battuta dei predoni', 'Due nemici in più', 22, LitePowerUp.braci),
  muraglia('Patto di ferro', '+25% Vita dei nemici', 28, LitePowerUp.riflusso),
  caccia(
    'Caccia al varco',
    'Nemici +15% velocità. Completa entro 40 s di arena',
    35,
    LitePowerUp.risonanza,
  );

  const LiteArenaTrial(this.label, this.risk, this.obser, this.power);
  final String label, risk;
  final int obser;
  final LitePowerUp power;
}

class LiteFloorPreview {
  const LiteFloorPreview({
    required this.floor,
    required this.biome,
    required this.encounter,
    required this.layout,
    required this.openingEnemies,
    required this.enemyKinds,
    this.openingReinforcements = 0,
    required this.special,
    required this.rest,
    required this.featuredPower,
    this.trial,
  });

  final int floor;
  final LiteBiome biome;
  final LiteEncounter encounter;
  final LiteFloorLayout layout;
  final int openingEnemies;
  final List<LiteEnemyKind> enemyKinds;
  final int openingReinforcements;
  final LiteEnemyKind? special;
  final bool rest;
  final LitePowerUp? featuredPower;
  final LiteArenaTrial? trial;
}

enum LiteFinalBossPhase {
  inactive,
  tangible,
  intangible,
  beamTangible,
  beamIntangible,
  defeated,
}

enum LiteEnemyKind {
  scostubandito('Scostubandito', 23, .53, 3.1, 8),
  granScostumato('Gran Scostumato', 96, 1.05, 2.05, 22),
  babyForestDemon('Baby Forest Demon', 31, .67, 3.4, 11),
  forestDemon('Forest Demon', 106, 1.28, 2.15, 24),
  slime('Slime', 24, .55, 2.65, 9),
  costrutto('Costrutto Minore', 105, .93, 1.85, 23),
  ragnoSaldatore('Ragno Saldatore', 34, .7, 2.45, 13),
  dronePostea('Drone runico di Postea', 25, .52, 3.8, 8),
  miruscyrus('Miruscyrus', 112, 1.1, 2.8, 23),
  luce('La tua Luce', 156, .74, 4.0, 16),
  ombra('La tua Ombra', 152, .76, 4.55, 18),
  veyrth('Veyrth', 188, 1.24, 1.4, 20),
  minionVeyrth('Eco di Veyrth', 1, .43, 3.85, 5),
  ecoSpeculare('Eco speculare', 4, .51, 3.75, 7),
  rasvyr('Rasvyr', 38, .69, 2.5, 14),
  orbryx('Orbryx', 29, .57, 3.6, 11),
  lupoLunare('Lupo Lunare', 42, .68, 3.7, 15),
  gablyn('Gablyn', 36, .52, 3.0, 12),
  guardiaLunare('Guardia Lunare', 44, .56, 3.0, 12),
  guardianoLunare('Guardiano Lunare', 86, .97, 2.5, 24),
  goblinColtello('Goblin col coltello', 17, .47, 4.25, 12),
  goblinFango('Goblin fangoso', 33, .52, 2.55, 4),
  goblinColla('Spara-colla', 30, .53, 2.65, 3),
  reGoblin('Re Goblin', 174, .81, 3.85, 15),
  pollo('Pollo di Brace', 15, .42, 4.0, 8),
  raganella('Raganella del Muschio', 23, .44, 3.25, 10),
  pipistrello('Pipistrello di Pece', 17, .39, 4.6, 7),
  guardiaSolare('Guardia Solare', 30, .53, 3.25, 10),
  eliteSolare('Guardia Elité Solare', 68, .64, 3.05, 14),
  guardianoSolare('Guardiano Solare', 154, 1.14, 1.9, 22),
  aberrazioneSolare('Aberrazione d’Oro e Marmo', 63, .80, 3.08, 14),
  eliteLunare('Guardia Elité Lunare', 61, .65, 3.25, 15),
  custodeLunare('Custode Lunare', 126, 1.06, 2.2, 21),
  demoneMinore('Demone Minore', 31, .48, 4.35, 9),
  demoneIntermedio('Demone Intermedio', 57, .70, 2.75, 12),
  demoneMaggiore('Demone Maggiore Prediletto', 72, .65, 3.68, 14),
  diavolo('Diavolo del Patto', 146, .94, 2.38, 19),
  divoramitu('Divoramitù · Miniboss', 122, 1.55, 2.3, 24),
  divoramituBoss('Divoramitù · Bocca della Cripta', 132, 1.85, 2.5, 23),
  arconte('Arconte delle Fratture', 312, 1.52, 1.7, 27),
  funerys('Funerys', 57, .62, 3.3, 15),
  vegliante('Vegliante di Bronzo', 104, .83, 2.1, 19),
  vesanybel('Vesanybel', 204, .91, 2.15, 22),
  sacrycrab('Sacrycrab', 68, .78, 3.25, 15),
  gelycryn('Gelycryn', 118, .95, 2.45, 20),
  thalvyr('Thalvyr', 219, 1.32, 2.25, 23),
  lapysrieth('Lapysrieth', 54, .64, 3.4, 16),
  nymboryth('Nymboryth', 127, 1.07, 3.0, 21),
  aerovyr('Aerovyr', 261, 1.30, 2.63, 26),
  baghest('Baghest', 265, 1.24, 2.55, 24),
  corrottoRosso('Baghest Slave', 48, .58, 3.8, 14),
  bunnys('Bunnys', 32, .47, 4.2, 0),
  cuccioloDivoramitu('Cucciolo di Divoramitù', 22, .48, 1.6, 0),
  moscaCampana('Mosca Campana', 30, .49, 3.35, 10),
  armadilloCorazzato('Armadillo Corazzato', 42, .55, 2.75, 13),
  solrel('Solrel · Osservatore del Sole', 37, .62, 3.28, 13),
  pustryth('Pustryth', 72, .74, 2.48, 16),
  golemCarne('Golem di Carne', 108, .97, 1.93, 19),
  rondineGuglie('Rondine delle guglie', 39, .53, 3.72, 12),
  gambio('Gambio', 24, .39, 3.65, 0),
  fayrek('Fayrek', 118, 1.12, 2.45, 19),
  mudBoar('Cinghiale del Fango', 52, .68, 2.85, 13),
  bipedMudBoar('Cinghiale del Fango Bipede', 72, .75, 3.03, 15),
  patalpa('Patalpa', 48, .57, 2.85, 12),
  megaPolloBionico('Mega Pollo Bionico', 380, 1.26, 2.45, 28),
  guardiaMinorePostea('Guardia minore di Postea', 38, .48, 3.08, 12),
  guardiaElitePostea('Guardia Élite di Postea', 79, .69, 2.76, 19),
  scienziatoPazzo('Scienziato Pazzo', 440, 1.38, 2.75, 35);

  const LiteEnemyKind(
    this.label,
    this.health,
    this.radius,
    this.speed,
    this.damage,
  );
  final String label;
  final int health;
  final double radius;
  final double speed;
  final int damage;

  bool get elite =>
      this == granScostumato ||
      this == forestDemon ||
      this == costrutto ||
      this == miruscyrus ||
      this == eliteSolare ||
      this == eliteLunare ||
      this == divoramitu ||
      this == vegliante ||
      this == gelycryn ||
      this == nymboryth ||
      this == pustryth ||
      this == golemCarne ||
      this == guardiaElitePostea;

  LiteHero? get playableBoss => switch (this) {
    luce => LiteHero.luce,
    ombra => LiteHero.ombra,
    veyrth => LiteHero.veyrth,
    reGoblin => LiteHero.reGoblin,
    vesanybel => LiteHero.vesanybel,
    _ => null,
  };

  bool get boss =>
      playableBoss != null ||
      this == guardianoSolare ||
      this == custodeLunare ||
      this == divoramituBoss ||
      this == diavolo ||
      this == arconte ||
      this == vesanybel ||
      this == thalvyr ||
      this == aerovyr ||
      this == baghest ||
      this == fayrek ||
      this == megaPolloBionico ||
      this == scienziatoPazzo;
  bool get echo => this == minionVeyrth || this == ecoSpeculare;

  String? get canonicalId => switch (this) {
    golemCarne => 'golem_carne',
    rondineGuglie => 'eiva_rondine_guglie',
    gambio => 'orea_gambio',
    fayrek => 'fayrek',
    mudBoar => 'ciclo_cinghiale_fango',
    bipedMudBoar => 'ciclo_cinghiale_fango_variante_bipede',
    _ => null,
  };

  double get _thirdGroundStrikePose => switch (this) {
    golemCarne => .46,
    rondineGuglie => .32,
    _ => .24,
  };

  List<LiteEnemyLivery> get canonicalLiveries => switch (this) {
    golemCarne => const [LiteEnemyLivery.marmo, LiteEnemyLivery.natura],
    rondineGuglie => const [LiteEnemyLivery.ocra, LiteEnemyLivery.perlaMagenta],
    gambio => const [LiteEnemyLivery.indacoSalvia, LiteEnemyLivery.gelsoAmbra],
    _ => const [],
  };

  static LiteEnemyKind readId(Object? source) =>
      values
          .where(
            (kind) =>
                kind.name == source ||
                source != null && kind.canonicalId == source,
          )
          .firstOrNull ??
      slime;

  static const regularLifeScale = 1.10;
  static const championLifeScale = 1.15;

  double get spawnLifeScale {
    if (echo) return 1;
    return elite || boss ? championLifeScale : regularLifeScale;
  }
}

enum LiteCompanion {
  errato(
    'Scostubandito errato',
    null,
    LiteEnemyKind.scostubandito,
    LiteWeapon.scettro,
    65,
    13,
  ),
  erratoVeterano(
    'Scostubandito veterano dell’errato',
    null,
    LiteEnemyKind.scostubandito,
    LiteWeapon.scettro,
    105,
    19,
  ),
  vedetta(
    'Vedetta Scostubandita',
    LiteEnemyKind.granScostumato,
    LiteEnemyKind.scostubandito,
    LiteWeapon.fucileScostubandito,
    46,
    9,
  ),
  drone(
    'Drone di Postea',
    LiteEnemyKind.miruscyrus,
    LiteEnemyKind.dronePostea,
    LiteWeapon.balestraRunica,
    38,
    10,
  ),
  granScostumato(
    'Gran Scostumato evocato',
    null,
    LiteEnemyKind.granScostumato,
    LiteWeapon.carabinaImpulsi,
    65,
    18,
  ),
  sentinella(
    'Sentinella di Pietra',
    LiteEnemyKind.costrutto,
    LiteEnemyKind.costrutto,
    LiteWeapon.spadaScudo,
    64,
    11,
  ),
  babyForestDemon(
    'Baby Forest Demon',
    LiteEnemyKind.forestDemon,
    LiteEnemyKind.babyForestDemon,
    LiteWeapon.guanti,
    51,
    12,
  ),
  scheletroFalce(
    'Scheletro con falce',
    null,
    LiteEnemyKind.costrutto,
    LiteWeapon.falceRunica,
    28,
    15,
  ),
  scheletroArco(
    'Scheletro arciere',
    null,
    LiteEnemyKind.costrutto,
    LiteWeapon.arco,
    22,
    11,
  ),
  piccolaMarea(
    'Piccola Marea',
    null,
    LiteEnemyKind.rasvyr,
    LiteWeapon.guanti,
    37,
    13,
  ),
  orbietto('Orbietto', null, LiteEnemyKind.orbryx, LiteWeapon.guanti, 30, 11),
  lumin('Lumin d’eco', null, LiteEnemyKind.slime, LiteWeapon.scettro, 24, 8),
  guardiaLunare(
    'Guardia Lunare',
    null,
    LiteEnemyKind.guardiaLunare,
    LiteWeapon.spadaScudo,
    43,
    14,
  ),
  guardianoLunare(
    'Guardiano Lunare',
    null,
    LiteEnemyKind.guardianoLunare,
    LiteWeapon.guanti,
    84,
    25,
  ),
  goblinColtello(
    'Goblin col coltello',
    null,
    LiteEnemyKind.goblinColtello,
    LiteWeapon.doppieLame,
    28,
    11,
  ),
  goblinFango(
    'Goblin fangoso',
    null,
    LiteEnemyKind.goblinFango,
    LiteWeapon.arco,
    33,
    4,
  ),
  goblinColla(
    'Spara-colla',
    null,
    LiteEnemyKind.goblinColla,
    LiteWeapon.arco,
    30,
    3,
  ),
  lupoAlleato(
    'Lupo Lunare alleato',
    null,
    LiteEnemyKind.lupoLunare,
    LiteWeapon.guanti,
    42,
    15,
  ),
  diavoloAlleato(
    'Diavolo alleato',
    null,
    LiteEnemyKind.diavolo,
    LiteWeapon.scettro,
    74,
    18,
  ),
  demoneMinoreEvocato(
    'Demone Minore',
    null,
    LiteEnemyKind.demoneMinore,
    LiteWeapon.guanti,
    43,
    13,
  ),
  guardiaDiLusier(
    'Guardia Solare della scorta',
    null,
    LiteEnemyKind.guardiaSolare,
    LiteWeapon.spadaScudo,
    47,
    14,
  ),
  eliteDiLusier(
    'Guardia Elité della scorta',
    null,
    LiteEnemyKind.eliteSolare,
    LiteWeapon.spadaScudo,
    81,
    21,
  ),
  demoneIntermedioEvocato(
    'Demone Intermedio',
    null,
    LiteEnemyKind.demoneIntermedio,
    LiteWeapon.falceRunica,
    76,
    18,
  ),
  divoramituMini(
    'Divoramitù Mini',
    LiteEnemyKind.divoramitu,
    LiteEnemyKind.cuccioloDivoramitu,
    LiteWeapon.guanti,
    42,
    9,
  ),
  bunnys(
    'Bunnys',
    LiteEnemyKind.bunnys,
    LiteEnemyKind.bunnys,
    LiteWeapon.guanti,
    34,
    0,
  ),
  saldino(
    'Saldino',
    null,
    LiteEnemyKind.ragnoSaldatore,
    LiteWeapon.bobinaPostea,
    38,
    9,
  ),
  frammentoLapysrieth(
    'Frammento di Lapysrieth',
    null,
    LiteEnemyKind.lapysrieth,
    LiteWeapon.guanti,
    46,
    8,
  ),
  armadilloCompagno(
    'Armadillo Corazzato',
    null,
    LiteEnemyKind.armadilloCorazzato,
    LiteWeapon.guanti,
    48,
    10,
  ),
  moscaCompagna(
    'Mosca Campana',
    null,
    LiteEnemyKind.moscaCampana,
    LiteWeapon.guanti,
    30,
    7,
  );

  const LiteCompanion(
    this.label,
    this.unlocksAfter,
    this.sprite,
    this.weapon,
    this._baseLife,
    this.damage,
  );

  final String label;
  final LiteEnemyKind? unlocksAfter;
  final LiteEnemyKind sprite;
  final LiteWeapon weapon;
  final double _baseLife;
  final double damage;

  double get life => _baseLife * 1.15;

  String get unlockKey => 'compagno-$name';
  LiteHero? get questHero => switch (this) {
    errato => LiteHero.scostubanditoErrato,
    erratoVeterano => LiteHero.scostubanditoVeteranoErrato,
    vedetta => LiteHero.scostubandito,
    drone => LiteHero.dronePostea,
    sentinella => LiteHero.sentinella,
    babyForestDemon => LiteHero.babyForestDemon,
    granScostumato ||
    scheletroFalce ||
    scheletroArco ||
    piccolaMarea ||
    orbietto ||
    lumin ||
    guardiaLunare ||
    guardianoLunare ||
    goblinColtello ||
    goblinFango ||
    goblinColla ||
    lupoAlleato ||
    diavoloAlleato ||
    demoneMinoreEvocato ||
    demoneIntermedioEvocato ||
    guardiaDiLusier ||
    eliteDiLusier ||
    divoramituMini ||
    bunnys ||
    saldino ||
    frammentoLapysrieth ||
    armadilloCompagno ||
    moscaCompagna => null,
  };
  String? get discovery => switch (this) {
    piccolaMarea => 'Spaccascheletri · abbatti tre Rasvyr durante la run. La sua chela respinge il bersaglio.',
    orbietto => 'Occhio per i segreti · trova una sala segreta a Orea Zalira. Rotolando, colpisce i nemici vicini.',
    divoramituMini => 'Sconfiggi il miniboss Divoramitù. Ogni 10 s si interra, colpisce riemergendo e lascia un cratere che rallenta i nemici ai bordi e li danneggia al centro. Gli alleati si muovono più in fretta e al centro attaccano al doppio della velocità.',
    bunnys => 'Sconfiggi un Bunnys: ti segue e cura un alleato. Se cade, la sua ultima cura raggiunge la squadra e non può essere rianimato.',
    saldino =>
      'Sconfiggi un Ragno Saldatore. Le sue scariche saltano fra due nemici.',
    frammentoLapysrieth => 'Sconfiggi un Lapysrieth. Il frammento protegge il proprietario con Scudo in pericolo.',
    armadilloCompagno => 'Avvicina un Armadillo nelle Isole delle radici. Il suo carapace assorbe parte dei danni mentre sperona.',
    moscaCompagna => 'Avvicina una Mosca nelle Isole delle radici. Il suo rintocco interrompe i nemici vicini.',
    lumin => 'Predatore speculare · un Doppelganger copia uno Slime. La sua scarica rallenta il bersaglio e fa più danni durante un attacco nemico.',
    goblinColla => 'Fanteria goblin · abbatti uno Spara-colla per arruolarlo nell’Open del Re',
    _ => null,
  };

  bool get isSkeleton => this == scheletroFalce || this == scheletroArco;
  bool get isFlameDemon =>
      this == demoneMinoreEvocato || this == demoneIntermedioEvocato;

  static LiteCompanion? unlockedBy(LiteEnemyKind kind) =>
      values.where((companion) => companion.unlocksAfter == kind).firstOrNull;
}

enum LiteScroll {
  dardo('Dardo arcano', 3),
  onda('Onda di Materia', 4),
  velo('Velo protettivo', 3),
  richiamo('Richiamo d’inchiostro', 4),
  raggioAlPlasma('Raggio al plasma', 4),
  braceErrante('Brace errante', 4),
  spaccaterra('Spaccaterra', 5),
  linfaVerde('Linfa verde', 4),
  falciLunari('Falci di Vaitern', 5);

  const LiteScroll(this.label, this.cost);
  final String label;
  final int cost;
  String get artwork => this == raggioAlPlasma
      ? 'assets/oculum/lite/pergamena-plasma.webp'
      : 'assets/oculum/lite/pergamena-$name-ink.webp';

  static const ordinary = [dardo, onda, velo, richiamo];
}

enum LiteLootKind {
  obser,
  scroll,
  healing,
  weapon,
  greenStone,
  refinedGreenGem,
  lunarSymbol,
}

enum LiteProjectileKind {
  normal,
  scythe,
  pulse,
  cannon,
  plasma,
  frostBolt,
  veyrthSphere,
  rifleBullet,
  rifleCritical,
  fireball,
  bomb,
  mud,
  glue,
  chakram,
  spiral,
  lunarCrescent,
  egg,
  solarBolt,
  solarRay,
  posteaRay,
  posteaEgg,
  inkEmber,
  pattoFiamma,
  cartaLusier,
  looseRock,
  solrelDisc,
  plagueDart,
  plagueAcidDart,
  megaPolloSegugio,
  megaPolloRaffica;

  static const _plagueAcidRank = 3;

  static LiteProjectileKind _plagueDartAt(int rank) =>
      rank >= _plagueAcidRank ? plagueAcidDart : plagueDart;

  bool get ricochets => this == fireball || this == inkEmber;
}

enum LiteImpactTarget {
  player,
  enemy,
  ally,
  clash,
  verdict,
  fissure,
  explosion,
  defeat,
  emberRebirth,
  artCast,
  chamberStrike,
  milestoneCast,
  fusionStrike,
  fiveFlames,
  bunnysHeal,
  frontierCast,
  bestiaryCast,
  assassinSlash,
  materiaDodge,
  banditSpotted,
  wardenCannon,
  wardenSwing,
  bellResonance,
  irideHeal,
  scientistShock,
  stormRelease,
  stormRebirth,
}

enum LiteEnemyIntangibility {
  closedChamber('Accesso chiuso'),
  enemyOpen('Open'),
  clash('Clash'),
  burrow('Sottoterra'),
  veyrthEchoes('Echi attivi'),
  mirrorPhase('Forma speculare'),
  shadowVeil('Velo d’ombra');

  const LiteEnemyIntangibility(this.label);
  final String label;
}

class LiteCombatImpact {
  LiteCombatImpact(
    this.target,
    this._id,
    this.position,
    this.time, {
    this.life = 0,
    this.shield = 0,
    this.intangible = false,
    this.intangibility,
    this.enemyKind,
    this.end,
    this.silent = false,
    this.mirror,
    this.livery,
    this.element,
    this.errato,
    this.secretId,
    this.fusionWeapon,
  });

  final LiteImpactTarget target;
  final int _id;
  int get subjectId => _id;
  Point<double> position;
  double time;
  double life;
  double shield;
  final bool intangible;
  final LiteEnemyIntangibility? intangibility;
  final LiteEnemyKind? enemyKind;
  final Point<double>? end;
  final bool silent;
  final LiteMirrorBuild? mirror;
  final LiteEnemyLivery? livery;
  final LiteDamageElement? element;
  final LiteErrato? errato;
  final String? secretId;
  final LiteWeapon? fusionWeapon;

  LiteEnemy? get fallenEnemy {
    final kind = enemyKind;
    if (target != LiteImpactTarget.defeat || end == null || kind == null) {
      return null;
    }
    return LiteEnemy(subjectId, kind, position, 1)
      ..hp = 0
      ..mirror = mirror
      ..livery = livery
      ..errato = errato;
  }

  List<Object?> _frame() => [
    target.index,
    _id,
    position.x,
    position.y,
    time,
    life,
    shield,
    intangible,
    enemyKind?.index,
    if (end != null) ...[end!.x, end!.y],
    if (silent) true,
    if (mirror != null ||
        livery != null ||
        element != null ||
        errato != null ||
        secretId != null ||
        fusionWeapon != null ||
        intangibility != null)
      {
        if (mirror case final build?) 'mirror': build._json(),
        if (livery case final coat?) 'livery': coat.name,
        if (element case final damageElement?) 'element': damageElement.name,
        if (errato case final variant?) 'errato': variant.name,
        if (secretId case final species?) 'secretId': species,
        if (fusionWeapon case final weapon?) 'fusionWeapon': weapon.name,
        if (intangibility case final reason?) 'intangibility': reason.name,
      },
  ];

  static LiteCombatImpact? _fromFrame(Object? value, double now) {
    if (value is! List || value.length < 9 || value.length > 13) return null;
    final visual = value.last is Map ? value.last as Map : null;
    final legacySize = value.length - (visual == null ? 0 : 1);
    if (legacySize < 9 || legacySize > 12) return null;
    final target = _int(value[0], -1);
    final kind = _int(value[8], -1);
    final at = _num(value[4], -1);
    if (target < 0 ||
        target >= LiteImpactTarget.values.length ||
        at < 0 ||
        at > now ||
        now - at > LiteRun.combatImpactDuration) {
      return null;
    }
    final mirror = visual?['mirror'];
    return LiteCombatImpact(
      LiteImpactTarget.values[target],
      _int(value[1]),
      Point(_num(value[2]), _num(value[3])),
      at,
      end: legacySize >= 11 ? Point(_num(value[9]), _num(value[10])) : null,
      silent: legacySize.isEven && value[legacySize - 1] == true,
      mirror: mirror is Map<String, dynamic>
          ? LiteMirrorBuild._read(mirror)
          : null,
      livery: LiteEnemyLivery.values
          .where((coat) => coat.name == visual?['livery'])
          .firstOrNull,
      element: LiteDamageElement.values
          .where((element) => element.name == visual?['element'])
          .firstOrNull,
      errato: LiteErrato.values
          .where((variant) => variant.name == visual?['errato'])
          .firstOrNull,
      secretId: visual?['secretId'] is String
          ? visual!['secretId'] as String
          : null,
      fusionWeapon: target == LiteImpactTarget.fusionStrike.index &&
              visual?['fusionWeapon'] is String
          ? LiteWeapon.values
                .where((weapon) => weapon.name == visual?['fusionWeapon'])
                .firstOrNull
          : null,
      life: max(0.0, _num(value[5])),
      shield: max(0.0, _num(value[6])),
      intangible: value[7] == true,
      intangibility: value[7] == true && target == LiteImpactTarget.enemy.index
          ? LiteEnemyIntangibility.values
                .where((reason) => reason.name == visual?['intangibility'])
                .firstOrNull
          : null,
      enemyKind: kind >= 0 && kind < LiteEnemyKind.values.length
          ? LiteEnemyKind.values[kind]
          : null,
    );
  }
}

class LiteObstacle {
  LiteObstacle(
    this.left,
    this.top,
    this.width,
    this.height, {
    this.breakable = false,
    this.secretGate = false,
    this.mapShortcut = false,
    this.fixedMap = false,
    this.dashGap = false,
    this.solarGate = false,
    this.atriumBarrier = false,
    this.amphoraObser,
    this.amphoraLunar = false,
    this.secretRosterCoverOwner,
    this.hp = 20,
  });
  final double left, top, width, height;
  final bool breakable, secretGate, solarGate, mapShortcut, fixedMap, dashGap;
  final bool atriumBarrier, amphoraLunar;
  final int? amphoraObser, secretRosterCoverOwner;
  double hp;
  Point<double> get center => Point(left + width / 2, top + height / 2);

  bool visibleAt(Point<double> p, double radius) =>
      _intersects(p.x, p.y, radius * radius);

  bool _intersects(double x, double y, double radiusSquared) {
    final nearestX = x.clamp(left, left + width);
    final nearestY = y.clamp(top, top + height);
    return _square(x - nearestX) + _square(y - nearestY) < radiusSquared;
  }

  Map<String, dynamic> _json() => {
    'left': left,
    'top': top,
    'width': width,
    'height': height,
    'breakable': breakable,
    if (secretGate) 'secretGate': true,
    if (mapShortcut) 'mapShortcut': true,
    if (dashGap) 'dashGap': true,
    if (fixedMap) 'fixedMap': true,
    if (solarGate) 'solarGate': true,
    if (atriumBarrier) 'atriumBarrier': true,
    if (amphoraObser case final amount?) 'amphoraObser': amount,
    if (amphoraLunar) 'amphoraLunar': true,
    if (secretRosterCoverOwner case final caster?)
      'secretRosterCoverOwner': caster,
    'hp': hp,
  };
  static LiteObstacle _read(Map<String, dynamic> json) => LiteObstacle(
    _num(json['left']),
    _num(json['top']),
    _num(json['width']),
    _num(json['height']),
    breakable: json['breakable'] == true,
    secretGate: json['secretGate'] == true,
    mapShortcut: json['mapShortcut'] == true,
    dashGap: json['dashGap'] == true,
    fixedMap: json['fixedMap'] == true,
    solarGate: json['solarGate'] == true,
    atriumBarrier: json['atriumBarrier'] == true,
    amphoraObser: json['amphoraObser'] is int
        ? _int(json['amphoraObser']).clamp(0, 70)
        : null,
    amphoraLunar: json['amphoraLunar'] == true,
    secretRosterCoverOwner: json['secretRosterCoverOwner'] is int
        ? _int(json['secretRosterCoverOwner'])
        : null,
    hp: _num(json['hp'], 20),
  );
}

/// Presentation follows displacement, so a blocked actor never walks in place.
class LiteStride {
  // A short key keeps additional moving actors within the co-op frame budget.
  static const _wireFacingKey = 'f';

  double _distance = 0;
  double _strength = 0;
  double _speed = 0;
  Point<double> _velocity = const Point(0, 0);
  LiteActorFacing? _receivedMovementFacing;
  bool? _walking;

  double get distance => _distance;
  double get strength => _strength;
  double get speed => _speed;
  bool? get walking => _walking;
  LiteActorFacing? get movingFacing =>
      _receivedMovementFacing ?? LiteActorFacing.fromDirection(_velocity);

  void _track(
    Point<double> start,
    Point<double> end,
    double elapsed, {
    bool? walking,
  }) {
    _walking = walking;
    _receivedMovementFacing = null;
    final displacement = start == end ? 0.0 : start.distanceTo(end);
    // A teleport has a separate effect. It does not play several steps.
    final travel = displacement <= 1.25 ? displacement : 0.0;
    _distance += travel;
    _speed = travel / elapsed;
    _velocity = travel > 0
        ? Point((end.x - start.x) / elapsed, (end.y - start.y) / elapsed)
        : const Point(0, 0);
    final target = (_speed / 1.1).clamp(0.0, 1.0);
    _strength += (target - _strength) * min(1.0, elapsed * 16);
    if (_strength < .005) _strength = 0;
  }

  void _reset() {
    _distance = _strength = _speed = 0;
    _velocity = const Point(0, 0);
    _receivedMovementFacing = null;
    _walking = null;
  }

  List<double> _frame() => [_distance, _strength, _speed];
  int? get _frameFacing => _speed > .03 ? movingFacing?.index : null;

  void _restore(Object? frame, {Object? walking, Object? facing}) {
    if (frame is! List || frame.length != 3) return;
    _walking = walking is bool ? walking : null;
    _distance = max(0.0, _num(frame[0]));
    _strength = _num(frame[1]).clamp(0.0, 1.0);
    _speed = _num(frame[2]).clamp(0.0, 35.0);
    _receivedMovementFacing = _speed > .03 &&
            facing is int &&
            facing >= 0 &&
            facing < LiteActorFacing.values.length
        ? LiteActorFacing.values[facing]
        : null;
  }
}

enum LiteEnemyLivery {
  braci('Braci', 1.22, 1.14),
  eclissi('Eclissi', 1.35, 1.23),
  marmo('Marmo', 1.23, 1.11),
  natura('Natura', 1.18, 1.12),
  ocra('Ocra', 1.16, 1.08),
  perlaMagenta('Perla e magenta', 1.22, 1.10),
  indacoSalvia('Indaco e salvia', 1.08, 1),
  gelsoAmbra('Gelso e ambra', 1.12, 1);

  const LiteEnemyLivery(this.label, this.lifeScale, this.damageScale);
  final String label;
  final double lifeScale, damageScale;
}

class LiteEnemy {
  LiteEnemy(
    this.id,
    this.kind,
    this.position,
    double maxHp, {
    double boarGraveHitFraction = LiteMudBoarCore.defaultGraveHitLifeFraction,
  }) : _maxHp = maxHp,
       hp = maxHp,
       _boarGraveHitFraction = boarGraveHitFraction.isFinite
           ? boarGraveHitFraction.clamp(.01, 1.0)
           : LiteMudBoarCore.defaultGraveHitLifeFraction,
      burrow =
          kind == LiteEnemyKind.divoramitu ||
              kind == LiteEnemyKind.divoramituBoss
          ? LiteBurrow()
          : null;
  final LiteBurrow? burrow;
  _LitePatalpaState? _patalpa;
  int? pupParent;
  int defeatedPups = 0;
  double get burrowSpeed => kind.speed + .3 * defeatedPups;
  LiteGuard? guard;
  final _activeGuard = _LiteBlock();
  LiteWeapon? get _guardWeapon => mirror?.weapon;
  bool get blocking => hp > 0 && stunned <= 0 && !conditions.frozen &&
      _activeGuard.active(_guardWeapon);
  LiteGuardVisual? get guardVisual => hp <= 0
      ? null
      : _activeGuard.visual(_guardWeapon, blocking);

  final int id;
  final LiteEnemyKind kind;
  Point<double> position;
  double _maxHp;
  double get maxHp => _maxHp;
  double hp;
  double _bossShieldCapacity = 0;
  double _bossShield = 0;
  double get bossShieldCapacity => _bossShieldCapacity;
  double get bossShield => _bossShield;

  void _restoreBossShield(Object? data) {
    if (data is! List || data.length != 2) return;
    _bossShieldCapacity = max(0.0, _num(data[0]));
    _bossShield = _num(data[1]).clamp(0.0, _bossShieldCapacity);
  }

  ({double lifeLost, double maximumLife})? _golemFight;
  ({double life, double maximumLife})? _boarCore;
  int? _clayTuskVictim;
  final double _boarGraveHitFraction;
  double get golemLifeLossRatio {
    final fight = _golemFight;
    return fight == null ? 0 : fight.lifeLost / fight.maximumLife;
  }

  void _restoreGolemFight(Object? value) {
    if (kind != LiteEnemyKind.golemCarne || value is! List || value.length != 2) {
      return;
    }
    final lost = _num(value[0]);
    final maximum = _num(value[1]);
    if (lost.isFinite && lost > 0 && maximum.isFinite && maximum >= 1) {
      _golemFight = (lifeLost: lost, maximumLife: maximum);
    }
  }

  double hitFlash = 0;
  double shockRemaining = 0;
  Point<double>? shockSource;
  int? _gambioThreat;
  double cooldown = .75;
  double windup = 0;
  Point<double>? attackTarget;
  bool _upgradedFayrek = false;
  bool _fayrekTechniqueCommitted = false;
  LiteFayrekAttack? _fayrekReleasedAttack;
  int? _fayrekBiteRecipient;
  int? _secretRecipient;
  double? _secretRadius;
  int _openDecisionNumber = 0;
  double _openDecisionAt = 0;
  bool _openEmergencyChecked = false;
  bool _openSpent = false;
  _EnemyOpen? _openQueued;
  _EnemyTacticalDash? _tacticalDash;
  _LitePatrolFlight? _patrolFlight;
  _LitePatrolItinerary? _patrolItinerary;
  double _patrolWaitUntil = 0;
  bool get crossingOnPatrol => _patrolFlight != null;
  double _tacticalDashAvailableAt = 0;
  bool get tacticallyDashing => _tacticalDash != null;
  bool get openSpent => _openSpent || (mirror?.openUses ?? 0) > 0;
  int get openDecisions => _openDecisionNumber;
  bool preparingBeam = false;
  bool mirrorSummon = false;
  bool _rushReinforcement = false;
  double clashRemaining = 0;
  Point<double> clashDirection = const Point(0, 0);
  double summonIn = 3;
  double beamReadyIn = 0;
  LiteMirrorBuild? mirror;
  _LiteCoopImpostor? _coopImpostor;
  final stride = LiteStride();
  List<double>? _tearUntil;
  final conditions = LiteConditionTimers._();
  double stunned = 0;
  double _bellReadyAt = 0;
  double muddied = 0;
  bool glueRetinue = false;
  int combatCycle = 0;
  LiteArchonAttack? archonAttack;
  LiteMegaPolloCue? _megaPolloCue;
  _LiteMegaPolloBreach? _megaPolloBreach;
  LitePosteaScientistCue? _scientistCue;
  int _scientistHealsUsed = 0;
  double _scientistHealRemaining = 0;
  LiteBossFacing? _bossFacing;
  LiteActorFacing? _poseFacing;
  LiteStormPattern? _stormPattern;
  int _stormPhase = 1;
  bool _stormRevived = false;
  int? chamberSeat;
  LiteThreatRank? _floorPrincipalRank;
  bool _floorOpeningEnemy = false;
  bool _openingPartyAttack = false;
  int chamberCycle = 0;
  double chamberWait = 0;
  bool exalted = false;
  bool fiveFlames = false;
  bool demonSummoned = false;
  final Set<int> _lusierStrikes = {};
  final _surpriseSpent = <int>{};
  LiteEnemyLivery? livery;
  LiteEnemyProfile? profile;
  double get liveryPower =>
      (livery?.damageScale ?? 1) * (fiveFlames ? 1.24 : 1);
  double get _baseAttackDamage =>
      kind.damage * liveryPower * (profile?.attackScale ?? 1) * _patalpaDamageScale;
  double get attackDamage => _baseAttackDamage * (1 + golemLifeLossRatio);
  LiteChamberWarning? chamberWarning;
  int get archonPhase => hp > maxHp * .5 ? 1 : 2;
  double _strikePose = 0;
  LiteSunkenCrabMove? _sunkenCrabMove;
  double _lapyguardShield = 0;
  Point<double>? _rondineHeading;
  void _restoreRondineHeading(Object? saved) {
    if (kind == LiteEnemyKind.rondineGuglie && saved is List) {
      _rondineHeading = LiteRun._unit(_point(saved));
    }
  }
  double get strikePose => _strikePose;
  void _restoreStrikePose(Object? value) {
    final maxPose = kind.fordBoar || kind == LiteEnemyKind.fayrek
        ? LiteMiddleRealmAttack.middleRealmStrikePose
        : kind._thirdGroundStrikePose;
    _strikePose = _num(value).clamp(0.0, maxPose);
  }

  bool? _bodyFacingRight;
  bool? get bodyFacingRight => _bodyFacingRight;
  bool? get bunnysFacingRight => _bodyFacingRight;

  bool _banditWarden = false;
  int? _floorChestIndex;
  LiteErrato? errato;
  double erratoWard = 0;
  bool get banditWarden => _banditWarden;

  String get name => [
    if (_floorChestIndex != null)
      'Mimic'
    else if (errato case final wrong?)
      wrong.label
    else if (_banditWarden)
      'Gran Scostumato Elité'
    else
      fiveFlames ? 'Diavolo delle Cinque Fiamme' : kind.label,
    if (exalted) 'Risvegliato',
    if (livery case final color?) color.label,
  ].join(' · ');
  double get radius => _secretRadius ?? (_banditWarden ? 2.5 : kind.radius);
  double get hitboxRadius => burrow == null ? radius : radius * .73;
  double get hitboxHalfLength => burrow == null ? 0 : radius * 1.22;
  Point<double> get hitboxAxis {
    final track = burrow;
    return track == null
        ? const Point(1, 0)
        : LiteRun._unit(track.end - track.start);
  }

  Point<double> closestHitboxPoint(Point<double> at) {
    if (burrow == null) return position;
    final axis = hitboxAxis;
    final delta = at - position;
    final along = (delta.x * axis.x + delta.y * axis.y).clamp(
      -hitboxHalfLength,
      hitboxHalfLength,
    );
    return position + axis * along;
  }

  bool hitboxContains(Point<double> at, {double extra = 0}) =>
      at.distanceTo(closestHitboxPoint(at)) <= hitboxRadius + extra;
  bool get attacking => windup > 0;
  bool get preparingSpheres =>
      kind == LiteEnemyKind.veyrth && hp > 0 && attacking && !preparingBeam;
  bool get cannonRaised => kind == LiteEnemyKind.granScostumato && attacking;

  Point<double> sphereDirection(int index) {
    final delta = (attackTarget ?? position) - position;
    final angle =
        atan2(delta.y, delta.x) + index * (2 * pi / LiteRun.finalSphereCount);
    return Point(cos(angle), sin(angle));
  }

  Map<String, dynamic> _json({bool includeEffects = false}) => {
    'id': id,
    'kind': kind.canonicalId ?? kind.name,
    'position': _savePoint(position),
    'maxHp': maxHp,
    if (_bodyFacingRight case final side?)
      (kind == LiteEnemyKind.bunnys ? 'bunnysFacingRight' : 'bodyFacingRight'):
          side,
    'hp': hp,
    if (_bossShieldCapacity > 0) 'bossShield': [_bossShieldCapacity, _bossShield],
    if (_golemFight case final fight?)
      'golemFight': [fight.lifeLost, fight.maximumLife],
    if (_boarCore case final core?) 'boarCore': [core.life, core.maximumLife],
    if (kind == LiteEnemyKind.mudBoar &&
        _boarGraveHitFraction != LiteMudBoarCore.defaultGraveHitLifeFraction)
      'boarGraveHitFraction': _boarGraveHitFraction,
    if (_clayTuskVictim case final target? when windup > 0)
      'clayTuskVictim': target,
    'hitFlash': hitFlash,
    if (_activeGuard.aiFrame case final block?) 'activeGuard': block,
    if (guard case final senses?) 'guard': senses.frame,
    if (errato case final wrong?) ...{
      'errato': wrong.name,
      'erratoWard': erratoWard,
    },
    if (stunned > 0) 'stun': stunned,
    if (conditions._frame case final active?) 'conditions': active,
    if (_tearUntil case final expiry? when expiry.isNotEmpty)
      'frozenTear': expiry,
    if (_coopImpostor case final impostor?) 'coopImpostor': impostor.frame,
    if (_bellReadyAt > 0) 'bellReadyAt': _bellReadyAt,
    if (muddied > 0) 'mud': muddied,
    if (shockSource case final source? when shockRemaining > 0) ...{
      'shockRemaining': shockRemaining,
      'shockSource': _savePoint(source),
      'gambioThreat': ?_gambioThreat,
    },
    'cooldown': cooldown,
    'windup': windup,
    if (sunkenCrabMove case final move?) 'sunkenCrabMove': move.name,
    if (_lapyguardShield > 0) 'lapyguardShield': _lapyguardShield,
    if (_rondineHeading case final heading? when attacking)
      'rondineHeading': _savePoint(heading),
    if (combatCycle != 0) 'combatCycle': combatCycle,
    if (livery case final color?) 'livery': color.name,
    if (profile case final stats?) 'attributes': stats._frame,
    if (chamberSeat case final seat?) ...{
      'chamberSeat': seat,
      if (_floorPrincipalRank case final rank?) 'floorPrincipal': rank.name,
      'chamberCycle': chamberCycle,
      'chamberWait': chamberWait,
      if (exalted) 'exalted': true,
      if (chamberWarning case final cue?) 'chamberWarning': cue.frame,
    },
    if (_floorOpeningEnemy) 'floorOpeningEnemy': true,
    if (_openingPartyAttack) 'openingPartyAttack': true,
    if (archonAttack case final attack? when attacking)
      'archonAttack': attack.name,
    if (_megaPolloCue case final cue? when attacking)
      'megaPolloCue': cue._frame,
    if (_megaPolloBreach case final breach?) 'megaPolloBreach': breach.frame,
    if (_scientistCue case final cue? when attacking)
      'scientistCue': cue._frame,
    if (_scientistHealsUsed > 0 || scientistHealRemaining > 0)
      'scientistHeal': [_scientistHealsUsed, scientistHealRemaining],
    if (_bossFacing case final facing?) 'bossFacing': facing.name,
    if (_bossFacing case final facing? when _hasPosteaBossFacing)
      'posteaBossFacing': facing.name,
    if (_poseFacing case final facing? when !_hasBossFacing)
      LiteEnemyPoseFacing._wireKey: facing.index,
    if (_stormPattern case final pattern? when attacking)
      'stormCue': [pattern.name, _stormPhase],
    if (_stormRevived) 'stormRevived': true,
    if (burrow case final track?) 'burrow': track.frame,
    if (_patalpa case final predator?) 'patalpa': predator.frame,
    if (pupParent case final parent?) 'pupParent': parent,
    if (defeatedPups > 0) 'defeatedPups': defeatedPups,
    if (includeEffects) ...{
      'stride': stride._frame(),
      LiteStride._wireFacingKey: ?stride._frameFacing,
    },
    if (_strikePose > 0 &&
        (includeEffects || kind.fordBoar || kind == LiteEnemyKind.fayrek))
      'strikePose': _strikePose,
    if (clashRemaining > 0) ...{
      'clashRemaining': clashRemaining,
      'clashDirection': _savePoint(clashDirection),
    },
    if (attackTarget != null) 'attackTarget': _savePoint(attackTarget!),
    if (_upgradedFayrek) 'upgradedFayrek': true,
    if (_fayrekTechniqueCommitted) 'fayrekTechniqueCommitted': true,
    if (fayrekReleasedAttack case final attack?)
      'fayrekReleasedAttack': attack.name,
    if (_fayrekBiteRecipient case final id? when attacking)
      'fayrekBiteRecipient': id,
    if (_secretRecipient case final id? when attacking) 'secretRecipient': id,
    if (_tacticalDashAvailableAt > 0)
      'tacticalDashAt': _tacticalDashAvailableAt,
    if (_tacticalDash case final dash?) 'tacticalDash': dash.frame,
    if (_patrolFlight case final patrol?) 'patrolFlight': patrol.frame,
    if (_patrolItinerary case final path?) 'patrolItinerary': path.frame,
    if (_patrolWaitUntil > 0) 'patrolWaitUntil': _patrolWaitUntil,
    if (_openDecisionNumber > 0 || _openSpent)
      'openDecision': [
        _openDecisionNumber,
        _openDecisionAt,
        _openEmergencyChecked,
        _openSpent,
        _openQueued?.name,
      ],
    if (kind == LiteEnemyKind.reGoblin || fiveFlames) 'summonIn': summonIn,
    if (fiveFlames) 'fiveFlames': true,
    if (demonSummoned) 'demonSummoned': true,
    if (_floorChestIndex case final index?) 'floorMimic': index,
    if (_lusierStrikes.isNotEmpty) 'lusierStrikes': _lusierStrikes.toList(),
    if (_surpriseSpent.isNotEmpty) 'surpriseSpent': _surpriseSpent.toList(),
    if (glueRetinue) 'glueRetinue': true,
    if (kind == LiteEnemyKind.veyrth) ...{
      'preparingBeam': preparingBeam,
      'summonIn': summonIn,
      'beamReadyIn': beamReadyIn,
    },
    if (mirror != null) 'mirror': mirror!._json(),
    if (mirrorSummon) 'mirrorSummon': true,
    if (_rushReinforcement) 'rushReinforcement': true,
  };
  void _readEnemyOpenDecision(Object? data) {
    if (data is! List || data.length != 5) return;
    _openDecisionNumber = _int(data[0]).clamp(0, 1000000);
    _openDecisionAt = max(0.0, _num(data[1]));
    _openEmergencyChecked = data[2] == true;
    _openSpent = data[3] == true;
    if (_openSpent) {
      _openQueued = _EnemyOpen.values
          .where((entry) => entry.name == data[4])
          .firstOrNull;
    }
  }

  static LiteEnemy _read(Map<String, dynamic> json) =>
      LiteEnemy(
          _int(json['id']),
          LiteEnemyKind.readId(json['kind']),
          _point(json['position']),
          max(1, _num(json['maxHp'], 1)),
          boarGraveHitFraction: _num(
            json['boarGraveHitFraction'], LiteMudBoarCore.defaultGraveHitLifeFraction,
          ),
        )
        ..errato = LiteErrato.values
            .where((kind) => kind.name == json['errato'])
            .firstOrNull
        .._readEnemyOpenDecision(json['openDecision'])
        .._tacticalDashAvailableAt = max(0.0, _num(json['tacticalDashAt']))
        .._tacticalDash = _EnemyTacticalDash.read(json['tacticalDash'])
        .._patrolFlight = _LitePatrolFlight.read(json['patrolFlight'])
        .._patrolItinerary = _LitePatrolItinerary.read(json['patrolItinerary'])
        .._patrolWaitUntil = max(0.0, _num(json['patrolWaitUntil']))
        ..erratoWard = _num(json['erratoWard']).clamp(0.0, 1000)
        .._floorChestIndex = switch (json['floorMimic']) {
          0 => 0,
          1 => 1,
          _ => null,
        }
        ..hp = _num(json['hp'])
        .._restoreBossShield(json['bossShield'])
        .._restoreSunkenCrab(json['sunkenCrabMove'], json['lapyguardShield'])
        .._restoreGolemFight(json['golemFight'])
        .._restoreBoarCore(json['boarCore'])
        .._clayTuskVictim = json['clayTuskVictim'] is int
            ? json['clayTuskVictim'] as int
            : null
        ..conditions._restore(json['conditions'], _num(json['hp']))
        .._restoreFrozenTear(json['frozenTear'])
        ..livery = LiteEnemyLivery.values
            .where((tone) => tone.name == json['livery'])
            .firstOrNull
        ..profile = LiteEnemyProfile._read(json['attributes'])
        ..guard = LiteGuard.read(json['guard'])
        .._bodyFacingRight = switch (json['bodyFacingRight'] ??
            json['bunnysFacingRight']) {
          final bool facingRight => facingRight,
          _ => null,
        }
        ..hitFlash = _num(json['hitFlash'])
        ..stunned = _num(json['stun']).clamp(0.0, .9)
        .._activeGuard.restoreAi(json['activeGuard'])
        .._coopImpostor = _LiteCoopImpostor.read(json['coopImpostor'])
        .._bellReadyAt = _num(json['bellReadyAt'])
        ..muddied = _num(json['mud']).clamp(0.0, .9)
        ..glueRetinue = json['glueRetinue'] == true
        ..shockRemaining = _num(json['shockRemaining'])
            .clamp(0, LiteRun.staffShockSlow)
        ..shockSource = json['shockSource'] == null
            ? null
            : _point(json['shockSource'])
        ..cooldown = _num(json['cooldown'])
        ..windup = _num(json['windup'])
        .._readMegaPollo(json['megaPolloCue'], json['megaPolloBreach'])
        .._readScientistCue(json['scientistCue'])
        .._readScientistHeal(json['scientistHeal'])
        .._stormRevived =
            json['kind'] == LiteEnemyKind.aerovyr.name &&
            json['stormRevived'] == true
        .._readStormCue(json['stormCue'])
        .._patalpa = json['kind'] == LiteEnemyKind.patalpa.name
            ? _LitePatalpaState.read(json['patalpa'])
            : null
        ..combatCycle = _int(json['combatCycle'])
        ..chamberSeat = json['chamberSeat'] is int
            ? _int(json['chamberSeat'])
            : null
        .._floorPrincipalRank = json['chamberSeat'] is int
            ? LiteThreatRank.values
                  .where(
                    (rank) =>
                        rank.name == json['floorPrincipal'] &&
                        rank != LiteThreatRank.normal,
                  )
                  .firstOrNull
            : null
        .._floorOpeningEnemy = json['floorOpeningEnemy'] == true
        .._openingPartyAttack = json['openingPartyAttack'] == true
        ..chamberCycle = _int(json['chamberCycle']).clamp(0, 1000000)
        ..chamberWait = _num(json['chamberWait']).clamp(0, 12)
        ..exalted = json['exalted'] == true
        ..chamberWarning = LiteChamberWarning.read(json['chamberWarning'])
        ..archonAttack = LiteArchonAttack.values
            .where((attack) => attack.name == json['archonAttack'])
            .firstOrNull
        ..stride._restore(
          json['stride'],
          facing: json['strideFacing'] ?? json[LiteStride._wireFacingKey],
        )
        .._restoreStrikePose(json['strikePose'])
        ..clashRemaining = _num(json['clashRemaining']).clamp(
          0.0,
          json['mirror'] is Map<String, dynamic>
              ? LiteMirrorBuild._maxDashDuration
              : LiteRun.clashDashDuration,
        )
        ..clashDirection = _point(json['clashDirection'])
        ..preparingBeam = json['preparingBeam'] == true
        ..mirrorSummon = json['mirrorSummon'] == true
        .._rushReinforcement = json['rushReinforcement'] == true
        ..summonIn = _num(json['summonIn'], 3)
        ..fiveFlames = json['fiveFlames'] == true
        ..demonSummoned = json['demonSummoned'] == true
        .._lusierStrikes.addAll(
          _list(json['lusierStrikes']).whereType<int>().take(24),
        )
        .._surpriseSpent.addAll(
          _list(json['surpriseSpent'])
              .whereType<int>()
              .where((id) => id >= 0)
              .take(LiteRun.maxCoopPlayers),
        )
        ..beamReadyIn = _num(json['beamReadyIn'])
        ..mirror = json['mirror'] is Map<String, dynamic>
            ? LiteMirrorBuild._read(json['mirror'] as Map<String, dynamic>)
            : null
        ..pupParent = json['pupParent'] is int ? _int(json['pupParent']) : null
        ..defeatedPups = _int(json['defeatedPups']).clamp(0, 2)
        ..burrow?.restore(json['burrow'])
        .._upgradedFayrek =
            json['kind'] == LiteEnemyKind.fayrek.name &&
            json['upgradedFayrek'] == true
        .._fayrekTechniqueCommitted = json['fayrekTechniqueCommitted'] == true
        .._fayrekBiteRecipient = json['fayrekBiteRecipient'] is int
            ? _int(json['fayrekBiteRecipient'])
            : null
        .._secretRecipient = json['secretRecipient'] is int
            ? _int(json['secretRecipient'])
            : null
        ..attackTarget = json['attackTarget'] == null
            ? null
            : _point(json['attackTarget'])
        .._gambioThreat = json['gambioThreat'] is int ? _int(json['gambioThreat']) : null
        .._readBossFacing(json['bossFacing'] ?? json['posteaBossFacing'])
        .._restorePoseFacing(json[LiteEnemyPoseFacing._wireKey])
        .._restoreFayrekReleasedAttack(json['fayrekReleasedAttack'])
        .._restoreRondineHeading(json['rondineHeading']);
}

class LiteMirrorBuild {
  LiteMirrorBuild({
    required this.hero,
    required this.weapon,
    required this.slots,
    required this.quantities,
    required this.learned,
    required this.oculum,
    required this.damage,
    required this.shield,
    this.powers = const {},
    this.chosenArt,
    this.secondaryArt,
    this.sourceLevel = 1,
    this.forgeRank = 0,
    this.playerId = 0,
    this.playerName,
  });

  static const _maxIntangible = 3.0;
  static double _dashDuration(int rank) => .29 + .055 * rank;
  static double get _maxDashDuration =>
      _dashDuration(LiteLearnedArt.passoSenzaLuce.maxRank);

  final LiteLearnedArt? chosenArt, secondaryArt;
  final int sourceLevel, forgeRank, playerId;
  final String? playerName;
  int learnedUses = 0;
  double techniqueCooldown = 4.2;
  double openCooldown = 6.5;
  double formRemaining = 0;
  int openUses = 0;
  final LiteHero hero;
  final LiteWeapon weapon;
  final List<LiteScroll> slots;
  final List<int> quantities;
  final Set<LiteScroll> learned;
  final double damage;
  final Map<LitePowerUp, int> powers;
  double oculum;
  double shield;
  double talentCooldown = 2;
  double artCooldown = 2;
  double secondaryArtCooldown = 2.4;
  double intangible = 0;
  double signatureCooldown = 2.5;
  double shadowVeilRemaining = 0;
  bool chargingVerdict = false;
  int actionCycle = 0;

  double power(LitePowerUp item) => item.valueAt(powers[item] ?? 0);

  Map<String, dynamic> _json() => {
    'hero': hero.name,
    'weapon': weapon.name,
    'slots': slots.map((scroll) => scroll.name).toList(),
    'quantities': [...quantities],
    'learned': learned.map((scroll) => scroll.name).toList(),
    'damage': damage,
    'oculum': oculum,
    'shield': shield,
    'powers': _savePowers(powers),
    'talentCooldown': talentCooldown,
    'artCooldown': artCooldown,
    'techniqueCooldown': techniqueCooldown,
    'mirrorOpen': openCooldown,
    if (openUses > 0) 'openUses': openUses,
    if (formRemaining > 0) 'mirrorForm': formRemaining,
    if (chosenArt case final art?) 'chosenArt': art.name,
    if (secondaryArt case final art?) ...{
      'secondaryArt': art.name,
      'secondaryArtCooldown': secondaryArtCooldown,
    },
    if (sourceLevel > 1) 'sourceLevel': sourceLevel,
    if (forgeRank > 0) 'forgeRank': forgeRank,
    if (playerId > 0) 'playerId': playerId,
    if (playerName != null) 'playerName': playerName,
    if (learnedUses > 0) 'learnedUses': learnedUses,
    'intangible': intangible,
    'signatureCooldown': signatureCooldown,
    'shadowVeilRemaining': shadowVeilRemaining,
    'chargingVerdict': chargingVerdict,
    'actionCycle': actionCycle,
  };

  static LiteMirrorBuild _read(Map<String, dynamic> json) {
    final quantities = _list(json['quantities']);
    return LiteMirrorBuild(
        hero: _enum(LiteHero.values, json['hero'], LiteHero.evasore),
        weapon: _enum(LiteWeapon.values, json['weapon'], LiteWeapon.spadaScudo),
        slots: _list(json['slots'])
            .map((name) => _enum(LiteScroll.values, name, LiteScroll.dardo))
            .take(4)
            .toList(),
        quantities: List.generate(
          LiteScroll.values.length,
          (i) => i < quantities.length ? _int(quantities[i]) : 0,
        ),
        learned: _list(json['learned'])
            .map((name) => _enum(LiteScroll.values, name, LiteScroll.dardo))
            .toSet(),
        oculum: _num(json['oculum']),
        damage: _num(json['damage']),
        shield: _num(json['shield']),
        powers: _readPowers(json['powers']),
        chosenArt: LiteLearnedArt.values
            .where((art) => art.name == json['chosenArt'])
            .firstOrNull,
        secondaryArt: LiteLearnedArt.values
            .where((art) => art.name == json['secondaryArt'])
            .firstOrNull,
        sourceLevel: max(1, _int(json['sourceLevel'])),
        forgeRank: _int(json['forgeRank']).clamp(0, 12),
        playerId: max(0, _int(json['playerId'])),
        playerName: json['playerName'] is String
            ? json['playerName'] as String
            : null,
      )
      ..openUses = max(0, _int(json['openUses']))
      ..openCooldown = _num(json['mirrorOpen'], 6.5).clamp(0, 32.0)
      ..formRemaining = _num(json['mirrorForm']).clamp(0, 10.0)
      ..learnedUses = max(0, _int(json['learnedUses']))
      ..techniqueCooldown = _num(json['techniqueCooldown'], 4.2).clamp(0, 12)
      ..talentCooldown = _num(json['talentCooldown'])
      ..artCooldown = _num(json['artCooldown'])
      ..secondaryArtCooldown = _num(
        json['secondaryArtCooldown'],
        2.4,
      ).clamp(0, 8)
      ..intangible = _num(json['intangible']).clamp(0.0, _maxIntangible)
      ..signatureCooldown = _num(json['signatureCooldown'], 2.5)
      ..shadowVeilRemaining = _num(json['shadowVeilRemaining']).clamp(0.0, 3.0)
      ..chargingVerdict = json['chargingVerdict'] == true
      ..actionCycle = _int(json['actionCycle']);
  }
}

Map<String, int> _savePowers(Map<LitePowerUp, int> powers) => {
  for (final entry in powers.entries) entry.key.name: entry.value,
};

Map<LitePowerUp, int> _readPowers(Object? input) => {
  if (input is Map)
    for (final power in LitePowerUp.values)
      if (_int(input[power.name]) > 0)
        power: min(LitePowerUp.maxRank, _int(input[power.name])),
};

class LiteBeam {
  LiteBeam(this.origin, this.direction, {int? casterId})
    : _casterId = casterId,
      end = origin;

  final Point<double> origin;
  final int? _casterId;
  Point<double> direction;
  Point<double> end;
  double remaining = LiteRun.finalBeamDuration;
  double coverContact = 0;
  double _pulseRemaining = 0;
  LiteObstacle? _cover;

  Map<String, dynamic> _json(List<LiteObstacle> obstacles) => {
    'origin': _savePoint(origin),
    if (_casterId != null) 'casterId': _casterId,
    'direction': _savePoint(direction),
    'end': _savePoint(end),
    'remaining': remaining,
    'coverContact': coverContact,
    'pulseRemaining': _pulseRemaining,
    'coverIndex': _cover == null ? -1 : obstacles.indexOf(_cover!),
  };

  static LiteBeam _read(
    Map<String, dynamic> json,
    List<LiteObstacle> obstacles,
  ) {
    final coverIndex = _int(json['coverIndex'], -1);
    final cover = coverIndex >= 0 && coverIndex < obstacles.length
        ? obstacles[coverIndex]
        : null;
    return LiteBeam(
      _point(json['origin']),
      _point(json['direction']),
      casterId: json['casterId'] is int ? json['casterId'] as int : null,
    )
      ..end = _point(json['end'])
      ..remaining = _num(json['remaining'])
      ..coverContact = cover == null ? 0 : _num(json['coverContact'])
      .._pulseRemaining = _num(json['pulseRemaining'])
      .._cover = cover;
  }
}

class LiteProjectile {
  LiteProjectile({
    required this.position,
    required this.direction,
    required this.speed,
    required this.remaining,
    required this.damage,
    this.fromEnemy = false,
    this.magic = false,
    this.boomerang = false,
    this.returning = false,
    this.ownerCanHeal = true,
    this.nonLethal = false,
    this.banditCapture = false,
    this.kind = LiteProjectileKind.normal,
    this.relicWeapon,
    this.loosePropKind = LiteLoosePropKind.rock,
    this.sourceCloneId,
    this.hostileSourceId,
    this.bounces = 0,
    bool ignites = false,
    bool carriesChill = false,
    Point<double>? origin,
  }) : _ignites = ignites,
       _carriesChill = carriesChill,
       origin = origin ?? position;

  Point<double> position, direction;
  final Point<double> origin;
  final bool _ignites, _carriesChill;
  final double speed, damage;
  double remaining;
  int bounces;
  double? eggFuse;
  bool get isMegaPolloEgg => fromEnemy && kind == LiteProjectileKind.posteaEgg;
  bool get _isMegaPolloSegugio =>
      fromEnemy && kind == LiteProjectileKind.megaPolloSegugio;
  bool get _isMegaPolloShot =>
      _isMegaPolloSegugio ||
      fromEnemy && kind == LiteProjectileKind.megaPolloRaffica;
  _LiteStaffSeek? _staffSeek;
  Point<double>? chakramAim;
  int chakramSide = 0;
  bool chakramOrbit = false;
  bool _secondaryChakramOrbit = false;
  int? lusierVolley;
  int briganteFlame = 0;
  int? _irideCast;
  _LiteBellStrike? _bellStrike;
  double age = 0;
  final bool fromEnemy, magic, boomerang, ownerCanHeal, nonLethal;
  final LiteProjectileKind kind;
  // The actual weapon in flight, captured before the owner can change gear.
  final LiteWeapon? relicWeapon;
  final LiteLoosePropKind loosePropKind;
  final bool banditCapture;
  static const _banditCaptureKinds = {
    LiteEnemyKind.scostubandito: LiteProjectileKind.rifleBullet,
    LiteEnemyKind.granScostumato: LiteProjectileKind.cannon,
  };
  final int? sourceCloneId;
  final int? hostileSourceId;
  bool _openingPartyAttack = false;
  bool returning;
  final Set<int> hit = {};

  // The reader supplies the defaults omitted from realtime frames.
  Map<String, dynamic> _json({
    bool compactWire = false,
    bool shortOrigin = false,
  }) => {
    'position': _savePoint(position),
    'direction': _savePoint(direction),
    // The short field either aliases position or carries the original point.
    if (shortOrigin)
      'o': position == origin &&
              position.x.isNegative == origin.x.isNegative &&
              position.y.isNegative == origin.y.isNegative
          ? true
          : _savePoint(origin)
    else
      'origin': _savePoint(origin),
    'speed': speed,
    'remaining': remaining,
    'damage': damage,
    if (!compactWire || age != 0 || age.isNegative) 'age': age,
    if (chakramAim case final heading?)
      'chakram': [_savePoint(heading), chakramSide, chakramOrbit],
    if (_secondaryChakramOrbit) 'secondaryChakramOrbit': true,
    if (lusierVolley case final salvo?) 'lusierVolley': salvo,
    if (briganteFlame > 0) 'briganteFlame': briganteFlame,
    if (_irideCast case final cast?) 'irideCast': cast,
    if (_bellStrike case final strike?)
      'bellStrike': [strike.actor, strike.chance],
    if (bounces > 0) 'bounces': bounces,
    if (_ignites) 'ignites': true,
    if (_carriesChill) 'carriesChill': true,
    if (eggFuse case final fuse?) 'eggFuse': fuse,
    if (_staffSeek case final seek?) 'staffSeek': seek.frame,
    if (!compactWire || fromEnemy) 'fromEnemy': fromEnemy,
    if (!compactWire || magic) 'magic': magic,
    if (!compactWire || boomerang) 'boomerang': boomerang,
    if (!compactWire || returning) 'returning': returning,
    if (!compactWire || !ownerCanHeal) 'ownerCanHeal': ownerCanHeal,
    if (!compactWire || nonLethal) 'nonLethal': nonLethal,
    if (!compactWire || banditCapture) 'banditCapture': banditCapture,
    if (kind != LiteProjectileKind.normal) 'kind': kind.name,
    if (relicWeapon case final item?) 'relicWeapon': item.name,
    if (kind == LiteProjectileKind.looseRock) 'looseProp': loosePropKind.name,
    if (sourceCloneId != null) 'sourceCloneId': sourceCloneId,
    if (!compactWire && hostileSourceId != null) 'enemySource': hostileSourceId,
    if (_openingPartyAttack) 'openingPartyAttack': true,
    if (!compactWire || hit.isNotEmpty) 'hit': hit.toList(),
  };
  static LiteProjectile _read(
    Map<String, dynamic> json, {
    bool legacyBanditCapture = false,
  }) =>
      LiteProjectile(
          position: _point(json['position']),
          direction: _point(json['direction']),
          origin: _point(
            json['o'] == true ? json['position'] : json['o'] ?? json['origin'],
          ),
          speed: _num(json['speed']),
          remaining: _num(json['remaining']),
          damage: _num(json['damage']),
          fromEnemy: json['fromEnemy'] == true,
          magic: json['magic'] == true,
          boomerang: json['boomerang'] == true,
          returning: json['returning'] == true,
          ownerCanHeal: json['ownerCanHeal'] != false,
          nonLethal: json['nonLethal'] == true,
          banditCapture:
              json['banditCapture'] == true ||
              (!json.containsKey('banditCapture') && legacyBanditCapture),
          kind: _enum(
            LiteProjectileKind.values,
            json['kind'],
            LiteProjectileKind.normal,
          ),
          relicWeapon: LiteWeapon._thrownRelicsByName[json['relicWeapon']],
          loosePropKind: _enum(
            LiteLoosePropKind.values,
            json['looseProp'],
            LiteLoosePropKind.rock,
          ),
          sourceCloneId: json['sourceCloneId'] as int?,
          hostileSourceId: json['enemySource'] is int
              ? json['enemySource'] as int
              : null,
          bounces: _int(json['bounces']).clamp(0, 6),
          ignites: json['ignites'] == true,
          carriesChill: json['carriesChill'] == true,
        )
        .._openingPartyAttack = json['fromEnemy'] == true &&
            json['openingPartyAttack'] == true
        ..age = _num(json['age'])
        ..briganteFlame = _int(json['briganteFlame']).clamp(0, 2)
        .._irideCast = _int(json['irideCast']) > 0
            ? _int(json['irideCast'])
            : null
        .._bellStrike = switch (json['bellStrike']) {
          [final int actor, final int chance] when chance > 0 && chance <= 25 =>
            (actor: actor, chance: chance),
          _ => null,
        }
        .._staffSeek = _LiteStaffSeek.read(json['staffSeek'])
        .._readChakram(json['chakram'])
        .._secondaryChakramOrbit = json['secondaryChakramOrbit'] == true
        ..lusierVolley = json['lusierVolley'] is int
            ? json['lusierVolley'] as int
            : null
        ..eggFuse = json['eggFuse'] is num
            ? _num(json['eggFuse']).clamp(0, .9)
            : null
        ..hit.addAll(_list(json['hit']).whereType<int>());
}

class LiteClone {
  LiteClone(
    this.position,
    this.hp,
    this.weapon, {
    this.summoned = false,
    this.companion,
    this.ownerId = 0,
    this.id = 0,
    this.expiresAfter,
    this.recruitedFloor,
    this.damageScale = 1,
    this.forgedWeapon = false,
    this.assassinDecoy = false,
    double forgedWard = 0,
    double? maxHp,
  }) : _baseMaxHp = maxHp ?? hp,
       _forgedWard = forgedWard;
  Point<double> position;
  double hp;
  final double _baseMaxHp;
  int _level = 1;
  int get level => _level;
  _LiteRarePetBond? _rarePetBond;
  LiteCapturedMonster? _capturedMonster;
  int? _capturedAttackTarget;
  Point<double>? _capturedAttackMark;
  int _capturedMove = 0;
  LiteCapturedMonster? get capturedMonster => _capturedMonster;
  LiteAttributes? get rarePetAttributes => _rarePetBond?.attributes;
  double get maxHp =>
      _rarePetBond?.life ?? _baseMaxHp * (1 + .06 * (_level - 1));

  void _growWith(int ownerLevel) {
    if (forgedWeapon) return;
    final target = ownerLevel.clamp(1, 99);
    if (_level == target) return;
    final fraction = (hp / maxHp).clamp(0.0, 1.0);
    _level = target;
    hp = maxHp * fraction;
  }

  LiteWeapon weapon;
  final bool summoned;
  final LiteCompanion? companion;
  final int ownerId;
  final int id;
  double? expiresAfter;
  final int? recruitedFloor;
  final double damageScale;
  final bool forgedWeapon;
  final bool assassinDecoy;
  double _forgedWard;
  bool get forgedProtected => _forgedWard > 0;
  final _activeGuard = _LiteBlock();
  _LiteBlock get _guardState => _activeGuard;
  LiteWeapon? get _guardWeapon =>
      companion == null && capturedMonster == null ? weapon : null;
  bool get blocking => hp > 0 && !conditions.frozen && _guardState.active(_guardWeapon);
  LiteGuardVisual? get guardVisual => hp <= 0
      ? null
      : _guardState.visual(_guardWeapon, blocking);
  double erratoWard = 0;
  double cooldown = .35;
  double downRemaining = 0;
  String? _revivalEyeCorpseArena;
  Point<double>? _escortLanding;
  _LitePetDash? _petDash;
  double _petDashCooldown = 0;
  double _escortSkillCooldown = 0;
  bool get petDashing => hp > 0 && !corrupted && _petDash != null;
  double _burrowCooldown = 0;
  Point<double>? _burrowDestination;
  double _burrowTime = 0;
  bool get burrowing => hp > 0 && _burrowDestination != null;
  Point<double>? get burrowDestination => _burrowDestination;
  double get burrowCooldown => _burrowCooldown;
  bool corrupted = false;
  final conditions = LiteConditionTimers._();
  final stride = LiteStride();
  Point<double> _poseAim = const Point(1, 0);
  double _swing = 0;
  double _preparingPose = 0;
  Point<double> get poseAim => _poseAim;
  double get preparingPose => hp > 0 && !corrupted ? _preparingPose : 0;
  double get swing => _swing;

  bool get canBeRevived =>
      !forgedWeapon && !assassinDecoy && companion != LiteCompanion.bunnys;
  bool get down => canBeRevived && hp <= 0 && downRemaining > 0;
  bool get fallen => down || hp <= 0 && _revivalEyeCorpseArena != null;
  void _takeDamage(double damage) {
    if (hp <= 0 || forgedProtected) return;
    hp = max(0, hp - damage);
    if (hp == 0) _activeGuard.releaseAi();
    if (hp == 0 && expiresAfter == null) {
      _revivalEyeCorpseArena = null;
      _escortLanding = null;
      _petDash = null;
      _burrowDestination = null;
      _burrowTime = 0;
      if (canBeRevived) downRemaining = LiteRun.allyRescueWindow;
    }
  }

  Map<String, dynamic> _json({bool includeEffects = false}) => {
    'position': _savePoint(position),
    'hp': hp,
    'maxHp': maxHp,
    if (_level > 1) 'allyLevel': _level,
    if (_activeGuard.aiFrame case final block?) 'activeGuard': block,
    if (_level > 1) 'allyBaseHp': _baseMaxHp,
    if (_rarePetBond case final bond?) 'rarePetBond': bond.frame,
    if (_capturedMonster case final source?) 'capturedMonster': source.frame,
    if (_capturedMonster != null && _capturedMove > 0) 'capturedMove': _capturedMove,
    if (_capturedAttackTarget case final target? when _capturedMonster != null && _preparingPose > 0) ...{
      'capturedTarget': target, 'capturedWindup': _preparingPose,
      if (_capturedAttackMark case final mark?) 'capturedMark': _savePoint(mark),
      if (!includeEffects) 'poseAim': _savePoint(_poseAim),
    },
    'weapon': weapon.name,
    'summoned': summoned,
    if (companion != null) 'companion': companion!.name,
    if (ownerId > 0) 'ownerId': ownerId,
    if (id > 0) 'id': id,
    if (expiresAfter case final remaining?) 'expiresAfter': remaining,
    if (recruitedFloor case final floor?) 'recruitedFloor': floor,
    if (damageScale != 1) 'damageScale': damageScale,
    if (forgedWeapon) 'forgedWeapon': true,
    if (assassinDecoy) 'assassinDecoy': true,
    if (forgedProtected) 'forgedWard': _forgedWard,
    if (erratoWard > 0) 'erratoWard': erratoWard,
    'cooldown': cooldown,
    'downRemaining': downRemaining,
    if (_revivalEyeCorpseArena case final String room when hp <= 0)
      'revivalEyeCorpseArena': room,
    if (corrupted) 'corrupted': true,
    if (conditions._frame case final active?) 'conditions': active,
    if (_escortLanding case final landing? when hp > 0)
      'escortLanding': _savePoint(landing),
    if (petDashing) 'petDash': _petDash!.frame,
    if (_petDashCooldown > 0) 'petDashCooldown': _petDashCooldown,
    if (_escortSkillCooldown > 0) 'escortSkillCooldown': _escortSkillCooldown,
    if (_burrowCooldown > 0) 'petBurrowCooldown': _burrowCooldown,
    if (burrowing) ...{
      'petBurrowDestination': _savePoint(_burrowDestination!),
      'petBurrowTime': _burrowTime,
    },
    if (includeEffects) ...{
      'stride': stride._frame(),
      (switch (this) {
        LiteCoopFighter(hero: LiteHero.evasore, weapon: LiteWeapon.arco) =>
          'strideFacing',
        _ => LiteStride._wireFacingKey,
      }): ?stride._frameFacing,
      'poseAim': _savePoint(_poseAim),
      if (_swing > 0) 'swing': _swing,
      if (preparingPose > 0) 'preparingPose': preparingPose,
    },
  };
  static LiteClone _read(Map<String, dynamic> json) {
    if (json['hiredUntilRoom'] != null &&
        _int(json['id']) > 0 &&
        LiteBountyContract.values.any(
          (contract) => contract.hero.name == json['hero'],
        )) {
      return LiteCoopFighter._fromWire(json, 0);
    }
    final species = LiteCompanion.values
        .where((entry) => entry.name == json['companion'])
        .firstOrNull;
    return LiteClone(
        _point(json['position']),
        _num(json['hp']),
        _enum(LiteWeapon.values, json['weapon'], LiteWeapon.spadaScudo),
        summoned: json['summoned'] == true,
        companion: species,
        ownerId: _int(json['ownerId']),
        id: _int(json['id']),
        expiresAfter: json['expiresAfter'] == null
            ? null
            : _num(json['expiresAfter']).clamp(0, LiteRun.maxSummonDuration),
        recruitedFloor: json['recruitedFloor'] is int
            ? _int(json['recruitedFloor'])
            : null,
        damageScale: _num(json['damageScale'], 1).clamp(.5, 6.0),
        forgedWeapon: json['forgedWeapon'] == true,
        assassinDecoy: json['assassinDecoy'] == true,
        forgedWard: _num(json['forgedWard']).clamp(0, 2),
        maxHp: max(
          1,
          _num(json['allyBaseHp'], _num(json['maxHp'], _num(json['hp'], 1))),
        ),
      )
      ..erratoWard = _num(json['erratoWard']).clamp(0, 1000)
      .._activeGuard.restoreAi(json['activeGuard'])
      ..conditions._restore(json['conditions'], _num(json['hp']))
      .._level = _int(json['allyLevel'], 1).clamp(1, 99)
      .._rarePetBond = species == null ? null : _LiteRarePetBond.read(json['rarePetBond'])
      .._capturedMonster = LiteCapturedMonster._read(json['capturedMonster'])
      .._capturedMove = _int(json['capturedMove']).clamp(0, 2)
      .._capturedAttackTarget = json['capturedTarget'] is int ? _int(json['capturedTarget']) : null
      .._capturedAttackMark = switch (json['capturedMark']) {
        [final num x, final num y] when x.isFinite && y.isFinite =>
          Point(x.toDouble(), y.toDouble()),
        _ => null,
      }
      ..cooldown = _num(json['cooldown'])
      ..stride._restore(
        json['stride'],
        facing: json['strideFacing'] ?? json[LiteStride._wireFacingKey],
      )
      .._poseAim = json['poseAim'] == null
          ? const Point(1, 0)
          : _point(json['poseAim'])
      .._swing = _num(json['swing'])
          .clamp(0.0, species?.wildRecruitable == true ? .45 : .23)
      .._preparingPose = _num(json['preparingPose'] ?? json['capturedWindup'])
          .clamp(0.0, json['capturedMonster'] is Map ? LiteArchonAttack.impact.windup : 1.0)
      .._petDash =
          (json['capturedMonster'] is Map || _LitePetDash.canUse(species))
          ? _LitePetDash.read(json['petDash'])
          : null
      .._petDashCooldown = _num(json['petDashCooldown'])
          .clamp(0, _LitePetDash.recovery)
      .._escortSkillCooldown = _num(json['escortSkillCooldown'])
          .clamp(0, LiteRun.springCooldown)
      .._burrowCooldown = _num(json['petBurrowCooldown']).clamp(0, 10)
      .._burrowDestination = json['petBurrowDestination'] == null
          ? null
          : _point(json['petBurrowDestination'])
      .._burrowTime = _num(json['petBurrowTime']).clamp(0, .62)
      .._escortLanding = json['escortLanding'] is List
          ? _point(json['escortLanding'])
          : null
      ..corrupted = json['corrupted'] == true
      ..downRemaining = _num(json['downRemaining'])
      .._revivalEyeCorpseArena = json['revivalEyeCorpseArena'] is String
          ? json['revivalEyeCorpseArena'] as String
          : null;
  }
}

class _LiteBanditSkills {
  int rounds = 0;
  bool dodgeReady = false;
  bool shieldRecovered = false;
  double punchCooldown = 0;
  double get punchPose =>
      max(0, punchCooldown - (LiteRun.springCooldown - .24));

  List<Object> get frame => [
    rounds,
    dodgeReady,
    shieldRecovered,
    punchCooldown,
  ];

  void restore(Object? value) {
    if (value is! List || value.length != 4) return;
    rounds = _int(value[0]).clamp(0, LiteRun.banditRifleCost);
    dodgeReady = value[1] == true;
    shieldRecovered = value[2] == true;
    punchCooldown = _num(value[3]).clamp(0.0, LiteRun.springCooldown);
  }
}

class _LiteBlock {
  _LiteBlock({
    this.lunar = false,
    this.bonus,
    this.fusedGuard,
  });
  static const breakDuration = .4;
  static const impactDuration = .16;
  final bool lunar;
  final int Function()? bonus;
  final bool Function()? fusedGuard;
  bool get _fused => fusedGuard?.call() == true;
  int get _baseCapacity => 100 + (bonus?.call() ?? 0);
  bool held = false;
  double exposedFor = 0;
  double brokenFor = 0;
  double impactFor = 0;
  double _noticeFor = 0;
  bool get exposed => exposedFor > 1e-9;

  double _baseWear = 0;
  double _shieldWear = 0;
  bool get worn => _baseWear + _shieldWear > 0;
  List<double> get frame => [_baseWear, _shieldWear];

  bool _hasShield(LiteWeapon? weapon) =>
      weapon?.moveset == LiteWeapon.spadaScudo || _fused;
  int get _extraShield => lunar ? 200 : 60;
  int get _fusionShield => ((_baseCapacity + _extraShield) * .50).round();
  int capacity(LiteWeapon? weapon) =>
      _baseCapacity +
      (_hasShield(weapon) ? _extraShield : 0) +
      (_fused ? _fusionShield : 0);
  double remaining(LiteWeapon? weapon) => max(
    0,
    capacity(weapon) - _baseWear - (_hasShield(weapon) ? _shieldWear : 0),
  );

  bool active(LiteWeapon? weapon) => held && brokenFor <= 0 && remaining(weapon) > 0;

  LiteGuardVisual? visual(LiteWeapon? weapon, bool blocking) =>
      blocking || impactFor > 0 || brokenFor > 0
          ? (resistance: blocking ? remaining(weapon) / capacity(weapon) : 0,
              impact: impactFor / impactDuration, broken: brokenFor / breakDuration)
          : null;

  double absorb(LiteWeapon? weapon, double damage) {
    final wearScale = exposed ? 1.3 : 1.0;
    final before = remaining(weapon);
    final blocked = min(before, damage * wearScale);
    if (blocked <= 0) return damage;
    spend(weapon, blocked);
    impactFor = impactDuration;
    if (held && blocked >= before) {
      releaseAi();
      brokenFor = breakDuration;
    }
    return max(0.0, damage - blocked / wearScale);
  }

  void spend(LiteWeapon? weapon, double amount) {
    final cost = min(remaining(weapon), amount);
    final base = min(_baseCapacity - _baseWear, cost);
    _baseWear += base;
    _shieldWear += cost - base;
  }

  void recover(LiteWeapon? weapon, [double amount = 10]) {
    final base = min(_baseWear, amount);
    _baseWear -= base;
    if (_hasShield(weapon)) {
      _shieldWear = max(0, _shieldWear - (amount - base));
    }
  }

  bool tick(double elapsed, {double? exposureElapsed}) {
    final staggered = brokenFor > 0;
    brokenFor = max(0.0, brokenFor - elapsed);
    impactFor = max(0.0, impactFor - elapsed);
    exposedFor = max(0.0, exposedFor - (exposureElapsed ?? elapsed));
    return staggered;
  }

  static double noticeHorizon(double training) => .34 + .14 * training;

  void chooseAiGuard(
    LiteWeapon? weapon,
    double elapsed,
    double training,
    bool threatened, {
    double reactionScale = 1,
  }) {
    if (!threatened) {
      releaseAi();
      recover(weapon, (17 + 10 * training) * elapsed);
      return;
    }
    _noticeFor = min(.38, _noticeFor + elapsed);
    if (_noticeFor >= (.38 - .33 * training) * reactionScale &&
        remaining(weapon) >= 24 - 16 * training) {
      held = true;
    }
  }

  void releaseAi() {
    held = false;
    _noticeFor = 0;
  }

  List<double>? get effectsFrame => impactFor > 0 || brokenFor > 0
      ? [impactFor, brokenFor]
      : null;

  void restoreEffects(Object? value) {
    final durations = _list(value);
    impactFor = _num(durations.elementAtOrNull(0)).clamp(0.0, impactDuration);
    brokenFor = _num(durations.elementAtOrNull(1)).clamp(0.0, breakDuration);
  }

  Map<String, dynamic>? get aiFrame =>
      worn || held || exposed || _noticeFor > 0 || effectsFrame != null
          ? {
              if (worn) 'wear': frame,
              if (held) 'held': true,
              if (exposed) 'exposed': exposedFor,
              if (_noticeFor > 0) 'notice': _noticeFor,
              if (effectsFrame case final effects?) 'effects': effects,
            }
          : null;

  void restoreAi(Object? value) {
    if (value is! Map) return;
    restore(value['wear']);
    restoreEffects(value['effects']);
    exposedFor = _num(value['exposed']).clamp(0.0, 1.0);
    held = value['held'] == true;
    _noticeFor = _num(value['notice']).clamp(0.0, .38);
  }

  void restore(Object? value) {
    if (value is List && value.length == 2) {
      _baseWear = _num(value[0]).clamp(0.0, _baseCapacity.toDouble());
      _shieldWear = _num(value[1])
          .clamp(0.0, (_extraShield + _fusionShield).toDouble());
      return;
    }
    final wear = _num(value).clamp(0.0, 160.0);
    _baseWear = min(100, wear);
    _shieldWear = wear - _baseWear;
  }
}

// A null ally in a rescue target represents the Master.
typedef _RescueTarget = ({LiteClone? ally});
typedef LiteRescueStatus = ({double progress, bool paused, bool reload});

LiteRescueStatus? _readRescueStatus(Object? frame) {
  if (frame is! List || frame.length != 3) return null;
  return (
    progress: _num(frame[0]).clamp(0.0, 1.0),
    paused: frame[1] == true,
    reload: frame[2] == true,
  );
}

class _LiteRescue {
  _LiteRescue(this.target, this.reload);

  final _RescueTarget target;
  final bool reload;
  double elapsed = 0;
  double pause = 0;

  LiteRescueStatus get status => (
    progress: elapsed / LiteRun.rescueDuration,
    paused: pause > 0,
    reload: reload,
  );
  List<Object> get frame => [status.progress, status.paused, status.reload];
}

class LiteMimicForm {
  const LiteMimicForm(this.kind, this.maxHp, this.originalHp, this.damage);
  final LiteEnemyKind kind;
  final double maxHp, originalHp, damage;

  List<Object> get frame => [kind.name, maxHp, originalHp, damage];

  static LiteMimicForm? read(Object? data) {
    if (data is! List || data.length != 4) return null;
    final kind = LiteEnemyKind.values
        .where((kind) => kind.name == data[0])
        .firstOrNull;
    if (kind == null || kind.boss || kind.echo) return null;
    return LiteMimicForm(
      kind,
      max(1.0, _num(data[1])),
      max(1.0, _num(data[2])),
      max(1.0, _num(data[3])),
    );
  }
}

class LiteCoopFighter extends LiteClone {
  LiteCoopFighter(
    this.account,
    this.name,
    this.hero,
    super.position,
    super.hp,
    super.weapon, {
    required super.id,
    super.ownerId,
    int? hiredUntilRoom,
    this.upgrades = const {},
    this.allowGlue = false,
    this.allowMechanicalChicken = false,
    bool customAttributes = false,
    bool assassinTactical = false,
  }) : _hiredUntilRoom = hiredUntilRoom,
       customAttributes = customAttributes && hero == LiteHero.duplicatore,
       assassinTactical = assassinTactical && hero == LiteHero.assassino,
       _attributes = _LiteAttributeGrowth(
         hero,
         customAttributes && hero == LiteHero.duplicatore,
       ) {
    this.weapon = _assassinPrimary(
      hero,
      this.weapon,
      tactical: this.assassinTactical,
    );
    ownedWeapons.add(this.weapon);
    if (hero == LiteHero.assassino) hp = maxHp;
  }

  final int? _hiredUntilRoom;
  bool get hired => _hiredUntilRoom != null;
  final bool assassinTactical;
  final bool customAttributes;
  final _LiteAttributeGrowth _attributes;
  double _assassinQuiet = _assassinQuietDelay;
  final _assassinBox = _LiteAssassinBox();
  double _assassinSideBlade = 0;
  bool get assassinBoxActive =>
      hero == LiteHero.assassino && hp > 0 && _assassinBox.active;
  final Set<LiteWeapon> ownedWeapons = {};
  final _quickLoadout = _LiteQuickLoadout();
  final bool allowGlue;
  final bool allowMechanicalChicken;
  final supply = LiteRestLoadout();
  double _hubCastCooldown = 0;
  double weaponArtCooldown = 0;
  final String account;
  final String name;
  LiteHero hero;
  final _night = _NightKit();
  LiteNightVisual get night => _night;
  final Map<LitePermanentUpgrade, int> upgrades;
  int get permanentDamage => upgrades[LitePermanentUpgrade.danni] ?? 0;
  Point<double> aim = const Point(1, 0);
  Point<double> movement = const Point(0, 0);
  bool firing = false;
  bool _attackHeld = false;
  double _heldRecovery = 0;
  double _chakramRecovery = 0;
  double _inputAge = 1;
  double _protection = 0;
  double _movementProtection = 0;
  double _shadowProtection = 0;

  void _protectMovement(double duration) {
    _movementProtection = max(_movementProtection, duration);
    _protection = max(_protection, duration);
  }

  double _dodgeCooldown = 0;
  double _staffCooldown = 0;
  double _bombCooldown = 0;
  double get bombCooldown => _bombCooldown;
  double _dashCooldown = 0;
  double _openCooldown = 0;
  int _openUsedInRoom = 0;
  double _plagueFormRemaining = 0;
  bool get plagueForm => _plagueFormRemaining > 0;
  double get plagueSeconds => _plagueFormRemaining;
  LiteMimicForm? _mimic;
  LiteMimicForm? get mimic => _mimic;
  int _teamBlockBonus = 0;
  int _tctBlockBonus = 0;
  late final _block = _LiteBlock(
    lunar: hero == LiteHero.cavaliereLunare,
    fusedGuard: () => _hasSwordFusion(
      weapon,
      _validWeaponFusion(supply._fusion, hero, assassinTactical, ownedWeapons),
    ),
    bonus: () =>
        (hero == LiteHero.brigantePet ? 20 + (level ~/ 5) * 60 : 0) +
        _teamBlockBonus + _tctBlockBonus +
        (upgrades[LitePermanentUpgrade.resistenza] ?? 0) *
            LitePermanentUpgrade.resistenza.points,
  );
  int get maxBlockResistance => _block.capacity(weapon);
  double get blockResistance => _block.remaining(weapon);
  bool get blockExposed => _block.exposed;
  @override
  _LiteBlock get _guardState => _block;
  @override
  LiteWeapon get _guardWeapon => weapon;
  @override
  bool get blocking =>
      connected && hp > 0 && _night.stun <= 0 && !conditions.frozen && _block.active(weapon);
  final _bandit = _LiteBanditSkills();
  double get openCooldown => _openCooldown;
  @override
  int get level => LiteRun.levelForExperience(experience);
  int get openGrade => LiteRun.openGradeFor(level);
  int get banditRounds => _bandit.rounds;
  bool get banditDodgeReady => _bandit.dodgeReady;
  double get banditPunchPose => _bandit.punchPose;
  double _springPose = 0;
  bool get springPunchActive => _springPose > 0;
  double get springPoseRemaining => _springPose;
  double _dashRemaining = 0;
  double _clashRemaining = 0;
  double _dashSpeed = 15;
  Point<double> _dashDirection = const Point(0, 0);
  double _windup = 0;
  double? _weaponReleasedAt;
  double? _rescuedAt;
  double get weaponWindup => _windup;

  double? weaponReleaseAge(double now) =>
      _arenaPoseAge(_weaponReleasedAt, now, .32);

  double? rescuedAge(double now) => _arenaPoseAge(_rescuedAt, now, .42);

  Point<double> _strike = const Point(0, 0);
  double get attackCooldown => _strike.magnitude > .001 ? cooldown : 0;
  Point<double> get weaponAim => attackCooldown > 0 ? _strike : aim;
  bool get preparingAttack => _windup > 0;
  bool get clashDashing => _clashRemaining > 1e-9;
  double get burstRemaining => _dashRemaining;
  Point<double> get burstDirection => _dashDirection;
  LiteActorFacing get playableFacing => LiteActorFacing.playable(
    stride: stride,
    aim: aim,
    dash: burstRemaining > 0 ? burstDirection : null,
    committedAttack: preparingAttack || attackCooldown > 0 || clashDashing
        ? weaponAim
        : null,
  );
  bool get reloading => _reload > 0;
  bool get isMoving => _dashRemaining > 0 || stride.speed > .03;
  bool _slow = false;
  int arrows = LiteRun.bowCapacity;
  double _reload = 0;
  _LiteRescue? _rescue;
  LiteRescueStatus? _rescueSnapshot;
  LiteRescueStatus? get rescueStatus => _rescue?.status ?? _rescueSnapshot;
  bool restUsed = false;
  @override
  double get maxHp =>
      (_mimic?.maxHp ??
          (super.maxHp +
                  (level - 1) * 10 +
                  _attributes.gain(LiteAttribute.resilienza, level) *
                      LiteAttributes.resilienceMultiplier(level)) *
              (plagueForm || _night.sanguine > 0 ? 2 : 1)) *
      supply._vampireLifeScale *
      supply._reysercthLifeScale *
      _assassinLifeScale(hero);
  double get maxOculum =>
      10.0 +
      (level - 1) * 2 +
      _attributes.gain(LiteAttribute.oculum, level) +
      (upgrades[LitePermanentUpgrade.oculum] ?? 0);
  double shield = 0;
  double oculum = 10;
  int experience = 0;
  int obser = 0;
  int ascensionDust = 0;
  int _eyeSymbols = 0;
  int crystals = 0;
  bool get protected => _protection > 1e-9 || _shadowProtection > 1e-9;
  bool get connected => _inputAge <= 1;

  Map<String, dynamic> _wire({
    required double time,
    required bool includeEffects,
  }) => {
    ..._json(includeEffects: includeEffects),
    'account': account,
    if (hired) 'hiredUntilRoom': _hiredUntilRoom,
    if (_dashCooldown > 0)
      (hired ? 'hireDashCooldown' : 'dashCooldown'): _dashCooldown,
    if (_dodgeCooldown > 0)
      (hired ? 'hireTalentCooldown' : 'talentCooldown'): _dodgeCooldown,
    if (_reload > 0) (hired ? 'hireReload' : 'reloadRemaining'): _reload,
    if (ownedWeapons.length > 1)
      'ownedWeapons': ownedWeapons.map((entry) => entry.name).toList(),
    ..._quickLoadout.frame,
    if (supply.active) 'supplies': supply.frame,
    if (allowGlue) 'allowGlue': true,
    if (allowMechanicalChicken) 'allowMechanicalChicken': true,
    'name': name,
    'hero': hero.name,
    if (includeEffects && stride.speed > .1 && stride.walking != null)
      'strideWalking': stride.walking,
    'baseHp': _baseMaxHp,
    if (hero == LiteHero.assassino) 'assassinTactical': assassinTactical,
    'customAttributes': customAttributes,
    'attributeGrowth': _attributes.frame,
    if (hero == LiteHero.assassino && _assassinQuiet > 0)
      'assassinQuiet': _assassinQuiet,
    if (assassinBoxActive) 'assassinBox': _assassinBox.witnesses.toList(),
    if (_assassinSideBlade > 0) 'assassinSideBlade': _assassinSideBlade,
    if (upgrades.isNotEmpty) 'upgrades': LitePermanentUpgrade.encode(upgrades),
    if (_shadowProtection > 0) 'shadowProtection': _shadowProtection,
    if (_movementProtection > 0) 'movementProtection': _movementProtection,
    if (conditions._frame case final active?) 'conditions': active,
    if (_staffCooldown > 0) 'staffCooldown': _staffCooldown,
    if (_chakramRecovery > 0) 'chakramRecovery': _chakramRecovery,
    if (_bombCooldown > 0) 'bombCooldown': _bombCooldown,
    if (_openCooldown > 0) 'openCooldown': _openCooldown,
    if (_openUsedInRoom > 0) 'openUsedInRoom': _openUsedInRoom,
    if (plagueForm) 'plagueForm': _plagueFormRemaining,
    if (_mimic case final form?) 'mimic': form.frame,
    if (_night.active) 'night': _night.frame,
    if (weaponArtCooldown > 0) 'weaponArtCooldown': weaponArtCooldown,
    if (_block.worn) 'blockWear': _block.frame,
    if (_block.exposed) 'blockExposedFor': _block.exposedFor,
    if (_block.effectsFrame case final effects?) 'blockEffects': effects,
    if (hired && _block._noticeFor > 0) 'blockNotice': _block._noticeFor,
    if (includeEffects && blocking) 'blocking': true,
    if (hero == LiteHero.scostubandito) 'banditSkills': _bandit.frame,
    'aim': _savePoint(aim),
    'arrows': arrows,
    if (restUsed) 'restUsed': true,
    if (includeEffects && _rescue != null) 'rescue': _rescue!.frame,
    'shield': shield,
    'protection': _protection,
    'springPose': _springPose,
    if (includeEffects && weaponReleaseAge(time) != null)
      'weaponReleasedAt': _weaponReleasedAt,
    if (includeEffects && rescuedAge(time) != null) 'rescuedAt': _rescuedAt,
    if (attackCooldown > 0 ||
        (includeEffects && weaponReleaseAge(time) != null))
      'strike': _savePoint(_strike),
    if (_windup > 0) 'windup': _windup,
    if (clashDashing) 'clashRemaining': _clashRemaining,
    if (_dashRemaining > 0) ...{
      'dashRemaining': _dashRemaining,
      'dashDirection': _savePoint(_dashDirection),
      'dashSpeed': _dashSpeed,
    },
    if (isMoving) 'movement': _savePoint(movement),
    'oculum': oculum,
    'experience': experience,
    'obser': obser,
    if (ascensionDust > 0) 'ascensionDust': ascensionDust,
    if (_eyeSymbols > 0) 'eyeSymbols': _eyeSymbols,
    'crystals': crystals,
    'connected': connected,
  };

  static LiteCoopFighter _fromWire(
    Map<String, dynamic> data,
    int teamBlockBonus,
  ) {
    final fighter = LiteCoopFighter(
      '${data['account']}',
      '${data['name']}',
      _enum(LiteHero.values, data['hero'], LiteHero.evasore),
      _point(data['position']),
      _num(data['baseHp'], _num(data['maxHp'], 100)),
      _enum(LiteWeapon.values, data['weapon'], LiteWeapon.arco),
      id: _int(data['id']),
      ownerId: data['hiredUntilRoom'] == null
          ? 0
          : max(0, _int(data['ownerId'])),
      hiredUntilRoom: data['hiredUntilRoom'] == null
          ? null
          : _int(data['hiredUntilRoom']).clamp(0, 512),
      customAttributes: data['customAttributes'] == true,
      assassinTactical: data['assassinTactical'] == true,
      allowGlue: data['allowGlue'] == true,
      allowMechanicalChicken: data['allowMechanicalChicken'] == true,
      upgrades: LitePermanentUpgrade.read(data['upgrades']),
    );
    final activeWeapon = fighter.weapon;
    fighter.ownedWeapons.clear();
    for (final id in _list(data['ownedWeapons'])) {
      if (LiteWeapon.values.where((entry) => entry.name == id).firstOrNull
          case final item?) {
        fighter.ownedWeapons.add(item);
      }
    }
    fighter.ownedWeapons.add(activeWeapon);
    fighter._quickLoadout.restore(data);
    return fighter
      ..hp = _num(data['hp'])
      .._assassinQuiet = _num(data['assassinQuiet'])
          .clamp(0, _assassinQuietDelay)
      .._assassinBox.restore(data['assassinBox'])
      .._assassinSideBlade = _num(data['assassinSideBlade'])
          .clamp(0, _assassinFollowThrough)
      ..aim = _point(data['aim'])
      ..cooldown = _num(data['cooldown'])
      ..stride._restore(
        data['stride'],
        walking: data['strideWalking'],
        facing: data['strideFacing'] ?? data[LiteStride._wireFacingKey],
      )
      .._windup = _num(data['windup'])
      .._weaponReleasedAt = _readArenaPoseTime(data['weaponReleasedAt'])
      .._rescuedAt = _readArenaPoseTime(data['rescuedAt'])
      .._strike = _point(data['strike'])
      .._dashRemaining = _num(data['dashRemaining'])
      .._clashRemaining = _num(data['clashRemaining'])
          .clamp(0.0, LiteRun.clashDashDuration)
      .._dashSpeed = _num(data['dashSpeed'], 15)
      .._dashDirection = _point(data['dashDirection'])
      ..movement = _point(data['movement'])
      ..arrows = _int(data['arrows'])
      ..restUsed = data['restUsed'] == true
      .._rescueSnapshot = _readRescueStatus(data['rescue'])
      ..downRemaining = _num(data['downRemaining'])
          .clamp(0.0, LiteRun.allyRescueWindow)
      .._revivalEyeCorpseArena = data['revivalEyeCorpseArena'] is String
          ? data['revivalEyeCorpseArena'] as String
          : null
      ..corrupted = data['corrupted'] == true
      ..conditions._restore(data['conditions'], _num(data['hp']))
      .._dashCooldown = _num(data['dashCooldown'] ?? data['hireDashCooldown'])
          .clamp(0.0, 1.1)
      .._dodgeCooldown = _num(
        data['talentCooldown'] ?? data['hireTalentCooldown'],
      ).clamp(0.0, 8.0)
      .._escortSkillCooldown = _num(data['escortSkillCooldown']).clamp(0.0, 8.0)
      .._reload = _num(data['reloadRemaining'] ?? data['hireReload'])
          .clamp(0.0, LiteRun.reloadDuration)
      ..shield = _num(data['shield'])
      ..oculum = _num(data['oculum'])
      .._staffCooldown = _num(data['staffCooldown'])
      .._chakramRecovery = _num(data['chakramRecovery']).clamp(0, .30)
      .._bombCooldown = _num(data['bombCooldown']).clamp(0.0, 5.5)
      .._openUsedInRoom = max(0, _int(data['openUsedInRoom']))
      .._openCooldown = _num(data['openCooldown'])
          .clamp(0.0, LiteRun.openRecovery)
      .._plagueFormRemaining = _num(data['plagueForm'])
          .clamp(0.0, LiteRun.plagueDurationFor(3))
      .._mimic = fighter.hero == LiteHero.doppelganger
          ? LiteMimicForm.read(data['mimic'])
          : null
      .._bandit.restore(data['banditSkills'])
      ..weaponArtCooldown = _num(data['weaponArtCooldown'])
          .clamp(0, LiteWeaponArt.weaponArtRecovery)
      .._teamBlockBonus = teamBlockBonus
      ..experience = _int(data['experience'])
      .._block.restore(data['blockWear'])
      .._block.exposedFor = _num(data['blockExposedFor']).clamp(0.0, 1.0)
      .._block.restoreEffects(data['blockEffects'])
      .._block._noticeFor = _num(data['blockNotice']).clamp(0.0, .38)
      .._block.held = data['blocking'] == true
      .._attributes.restore(
        data['attributeGrowth'],
        LiteRun.levelForExperience(_int(data['experience'])),
      )
      ..obser = _int(data['obser'])
      ..ascensionDust = max(0, _int(data['ascensionDust']))
      .._eyeSymbols = max(0, _int(data['eyeSymbols']))
      ..crystals = _int(data['crystals'])
      .._protection = _num(data['protection'])
      .._shadowProtection = _num(data['shadowProtection'])
      .._movementProtection = _num(data['movementProtection'])
          .clamp(0.0, 3 * LiteRun.openPower)
      .._night.restore(data['night'])
      ..supply.restore(data['supplies'])
      .._springPose = _num(data['springPose'])
      .._inputAge = data['connected'] == true ? 0 : 2;
  }
}

class LiteLoot {
  LiteLoot(
    this.position,
    this.kind,
    this.amount, {
    this.scroll,
    this.weapon,
    this.nonSolarOnly = false,
  });
  Point<double> position;
  final LiteLootKind kind;
  final int amount;
  final LiteScroll? scroll;
  final LiteWeapon? weapon;
  final bool nonSolarOnly;
  Map<String, dynamic> _json() => {
    'position': _savePoint(position),
    'kind': kind.name,
    if (nonSolarOnly) 'nonSolarOnly': true,
    'amount': amount,
    'scroll': scroll?.name,
    if (weapon != null) 'weapon': weapon!.name,
  };
  static LiteLoot _read(Map<String, dynamic> json) => LiteLoot(
    _point(json['position']),
    _enum(LiteLootKind.values, json['kind'], LiteLootKind.obser),
    _int(json['amount']),
    nonSolarOnly: json['nonSolarOnly'] == true,
    scroll: json['scroll'] == null
        ? null
        : _enum(LiteScroll.values, json['scroll'], LiteScroll.dardo),
    weapon: json['weapon'] == null
        ? null
        : _enum(LiteWeapon.values, json['weapon'], LiteWeapon.falceRunica),
  );
}

class LiteQuest {
  LiteQuest(this.id, this.name, this.target, this.reward, {this.major = false});
  final String id, name;
  final int target, reward;
  final bool major;
  int current = 0;
  bool get complete => current >= target;
  Map<String, dynamic> _json() => {
    'id': id,
    'name': name,
    'target': target,
    'reward': reward,
    'major': major,
    'current': current,
  };
  static LiteQuest _read(Map<String, dynamic> json) => LiteQuest(
    json['id'] as String,
    switch (json['name'] as String) {
      'Abbatti l\u00e2\u20ac\u2122\u00c3\u00a9lite' => 'Abbatti l’élite',
      'Porta l’Arconte alla terza fase' => 'Porta l’Arconte alla seconda fase',
      final name => name,
    },
    _int(json['target']),
    _int(json['reward']),
    major: json['major'] == true,
  )..current = _int(json['current']);
}

/// Deterministic real-time simulation. Visual assets, input and persistence I/O
/// stay outside the simulation. All distances are measured in world metres.
class LiteRun {
  LiteRun({
    required this.seed,
    bool enableSeed67Challenge = true,
    this.progressId,
    this.allowGlue = false,
    this.allowMechanicalChicken = false,
    this.explorationRoutes = false,
    this.suspendedRoutes = false,
    this.compassChambers = false,
    this.canonicalEncounters = false,
    this.cyclicFloorEncounters = false,
    this.bossShieldRules = false,
    this.coopOpeningLifeBalance = false,
    this.coopOpeningQuantityBalance = false,
    this.coopOpeningDamageBalance = false,
    this.rareRevivalSites = false,
    bool enableSeed67Map = true,
    required this.hero,
    bool customAttributes = false,
    bool assassinTactical = false,
    required LiteWeapon weapon,
    this.difficulty = LiteDifficulty.medio,
    this.biome = LiteBiome.campo,
    int playerCount = 1,
    Map<LitePermanentUpgrade, int> upgrades = const {},
  }) : _rng = _LiteRandom(seed),
       _seed67Challenge = seed == 67 && enableSeed67Challenge,
       upgrades = Map.unmodifiable(upgrades),
       customAttributes = customAttributes && hero == LiteHero.duplicatore,
       assassinTactical = assassinTactical && hero == LiteHero.assassino,
       playerCount = playerCount.clamp(1, maxCoopPlayers),
       _startingBiome = biome,
       _seed67Map = enableSeed67Map && seed == 67,
       weapon = hero.startingWeapon(weapon, assassinTactical: assassinTactical),
       livesRemaining = difficulty.revives {
    ownedWeapons.add(this.weapon);
    hp = maxHp;
    oculum = maxOculum;
    _startStage();
  }

  final int seed;
  final bool _seed67Challenge;
  double get _seedEnemyScale => _seed67Challenge ? 1.25 : 1;
  final String? progressId;
  final bool allowGlue;
  final bool cyclicFloorEncounters;
  final bool bossShieldRules;
  final bool coopOpeningLifeBalance;
  final bool coopOpeningQuantityBalance;
  final bool coopOpeningDamageBalance;
  final bool rareRevivalSites;
  bool allowMechanicalChicken;
  final bool explorationRoutes;
  final bool suspendedRoutes;
  final bool compassChambers;
  final bool canonicalEncounters;
  final _canonicalKits = <String, _CanonicalKit>{};
  int? _compassChamberIndex;
  final bool _seed67Map;
  bool _suspendedFloor = false;
  String? _routedFloorArena;
  bool _regionalRoutes = false;
  bool _remoteBossChamber = false;
  final _floorWings = _LiteFloorWingsState();
  bool _reachedChamber = false;
  (String, Point<double>)? _explorationMerchantSite;
  (String, LiteRestStation)? _patalpaLostStation;
  final bool assassinTactical;
  final bool customAttributes;
  late final _attributes = _LiteAttributeGrowth(hero, customAttributes);
  bool get hasGlue =>
      allowGlue || achievements.contains(LiteCompanion.goblinColla.unlockKey);
  final groundShots = <LiteGroundShot>[];
  final _stareyesWaves = <LiteStareyesWave>[];
  final _divoramituFields = <LiteDivoramituField>[];
  Iterable<LiteDivoramituField> get divoramituFields => _divoramituFields;
  final supply = LiteRestLoadout();
  final fauna = <LiteEnemy>[];
  final _chickenTrial = <int, double>{};
  final _provokedRooms = <int>{};
  final _nature = _LiteMotherNature();
  final _sparedRooms = <int>{};
  bool restHub = false;
  LiteSolarPhase? solarPhase;
  Point<double>? solarStairs;
  bool get solarCampaign => hero.solar;
  LiteRealm? realm;
  int actRoom = 0;
  int thirdRoom = 0;
  bool _thirdSideRouteGenerated = false;
  bool _thirdMarketGenerated = false;
  // Null before the optional encounter, zero after resolution, otherwise its ID.
  int? _thirdSideGuard;
  int _secretDepth = 0, _secretWave = 0;
  LiteSecretMaze? _secretMazeCache;
  LiteSecretFloor? _expandedSecretLayout;
  double _secretHazardSince = 0;
  int _secretHazardPulse = -1;
  final _secretActors = <int, String>{};
  final _secretMoves = <int, String>{};
  final _secretMoveRound = <int, int>{};
  String? _mappedFloor;
  (String, LiteHiddenTreasureRoute, bool, bool)? _hiddenTreasure;
  _LiteAttachedSecret? _attachedSecret;
  final _hiddenChallenge = _LiteHiddenChallenge();
  final _secretRelics = <String, Set<LiteSecretRelic>>{};
  final _clownHammerSwings = <int, List<_LiteClownHammerSwing>>{};
  int _mappedSectors = 0;
  Point<double>? _mapWaypoint;
  bool _walking = false;
  double? _arenaEventStart;
  final _expansionArenas = <String, _LiteExpansionArenaState>{};
  _LiteAnnexArenaState? _annexArena;
  LiteFieldEvent? _fieldEvent;
  String? _claimedWell;
  final actRelics = <LiteActRelic>[];
  int _actRelicClaims = 0;
  int _actRelicRevision = 0;
  double weaponArtCooldown = 0;
  int _goblinWave = 0;
  _LiteDesertEye? _desertEye;
  String get slimeCreditId => progressId ?? 'legacy-$seed-${hero.name}';
  int slimeKills = 0;
  double get slimeDashCooldown => _night.utility;
  final _night = _NightKit();
  LiteNightVisual get night => _night;
  LiteHero hero;
  double _assassinQuiet = _assassinQuietDelay;
  final _assassinBox = _LiteAssassinBox();
  final LiteDifficulty difficulty;
  final int playerCount;
  final Map<LitePermanentUpgrade, int> upgrades;
  final _LiteRandom _rng;
  LiteBiome _startingBiome;
  LiteBiome biome;
  LiteFloorLayout floorLayout = LiteFloorLayout.standard;
  LiteArenaTrial? arenaTrial;
  double _trialStart = 0;
  int? get trialSecondsLeft =>
      arenaTrial == LiteArenaTrial.caccia && !stageClear
      ? max(0, (40 - (time - _trialStart)).ceil())
      : null;
  LiteWeapon weapon;
  int stage = 0;
  int level = 1;
  int exp = 0;
  int obser = 0;
  int crystals = 0;
  int ascensionDust = 0;
  final _dustZones = <String>{};
  final _legacyHostDustZones = <String>{};
  int spentOculum = 0;
  int livesRemaining;
  double hp = 100;
  double oculum = 10;
  double shield = 0;
  Point<double> position = _spawn;
  Point<double> aim = const Point(1, 0);
  final List<LiteEnemy> enemies = [];
  final List<LiteProjectile> projectiles = [];
  final _solrelMarks = <(bool, int, int), (int, double)>{};
  final List<LiteClone> clones = [];
  final List<LiteCoopFighter> coopFighters = [];
  _LiteCloudWeatherState? _cloudWeather;
  _LitePosteaOrganization? _posteaOrganization;
  int _eyeSymbols = 0;
  final _eyeSymbolBosses = <int>{};
  final _eyeRelicUpgrades = <String, Set<LiteEyeRelicUpgrade>>{};
  final List<LiteObstacle> obstacles = [];
  final List<LiteLoot> loot = [];
  final _inventoryDrops = <LiteInventoryDrop>[];
  final List<LiteCombatImpact> _combatImpacts = [];
  final _alertSignals = _LiteAlertSignals();
  _LiteBossRush? _bossRush;
  final _recentBossDefeats = <_RushBoss>[];
  _BanditEscape? _banditEscape;
  final _banditHunt = _LiteBanditHunt();
  bool _pendingBanditCapture = false;
  final _downedCoopDeadlines = <int, double>{};
  final _revivalEye = _LiteRevivalEye();
  final _assassinStealth = _LiteAssassinStealth();
  final _burstTraces = <int, LiteBurstTrace>{};
  Iterable<LiteBurstTrace> get burstTraces => _burstTraces.values;
  LiteBurstTrace? burstTraceFor(int fighterId) => _burstTraces[fighterId];
  final Map<LitePowerUp, int> _powerRanks = {};
  final Map<LiteRestItem, int> _marketRanks = {};
  int _partyRevivalTokenPurchases = 0;
  final _hiredAt = <(int, String)>{};
  final List<LitePowerUp> _powerOffers = [];
  final List<LiteQuest> quests = [];
  final _optionalMissions = <LiteQuest>[];
  Iterable<LiteQuest> get missions => quests.followedBy(_optionalMissions);
  final List<LiteWeapon> ownedWeapons = [];
  final _quickLoadout = _LiteQuickLoadout();
  final List<int> scrolls = List.filled(LiteScroll.values.length, 0);
  final List<LiteScroll> equippedScrolls = [...LiteScroll.ordinary];
  final Set<LiteScroll> learnedScrolls = {};
  final Set<String> achievements = {};
  final List<int> bossCrystalGrades = [];
  int dodgeCharges = 1;
  int maxDodgeCharges = 1;
  int dodgeLevel = 0;
  double time = 0;
  double _sightClock = 0;
  final conditions = LiteConditionTimers._();
  final _enemyMemory = _LiteEnemyMemory();
  LiteEnemyMemoryCheckpoint? _enemyMemoryCheckpoint;
  final _impostorFloors = <int>[];
  int _lastImpostorCheck = -1;
  _LiteBellStrike? _activeBellStrike;
  String? _sightArena;
  final _humanSpotting = <int, _LiteSpotting>{};
  final _aggressiveSight = <int, LiteGuard>{};
  List<_LiteSeenActor> _humanEyes = const [];
  bool stageClear = false;
  (String, double)? _bossFloorSkull;
  String? _irideLedgerFloor;
  final _irideReceipts = <String, Set<int>>{};
  final _irideCompanionSlots = <int, String>{};
  bool eliteDefeated = false;
  LiteTctMatch? _tctMatch;
  int _tctRound = 0;
  final _tctFoodGuardSpent = <String>{};
  final _tctPotionsUsed = <String, int>{};
  final _tctCompanions = <int, LiteTctPurchase>{};
  final _tctShock = <int, double>{};
  final _tctPetStun = <int, double>{};
  bool dead = false;
  bool victorious = false;
  bool shopOpen = false;
  String? _baghestEncounter;
  final _redGrips = <int, int>{};
  final _dashLandings = <int, Point<double>>{};
  final _freeDashOrigins = <int, Point<double>>{};
  bool restUsed = false;
  bool _eliteReleased = false;
  bool _finalBossDefeated = false;
  LiteBeam? _activeBeam;
  int _nextId = 1;
  final _allyTrades = <LiteAllyTrade>[];
  int _allyTradeRevision = 0;
  bool _rarePetSold = false;
  double _attackCooldown = 0;
  bool _attackHeld = false;
  double _heldRecovery = .30;
  double _chakramRecovery = 0;
  double _windup = 0;
  double? _weaponReleasedAt;
  double? _secondBladeReleasedAt;
  double? _rescuedAt;
  double get weaponWindup => _windup;

  double? weaponReleaseAge(double now) =>
      _arenaPoseAge(_weaponReleasedAt, now, .32);

  double? secondBladeReleaseAge(double now) =>
      _arenaPoseAge(_secondBladeReleasedAt, now, .23);

  double? rescuedAge(double now) => _arenaPoseAge(_rescuedAt, now, .42);

  double _invulnerability = 0;
  double _hitProtectionRemaining = 0;
  double _clashRemaining = 0;
  double _burstTime = 0;
  double _burstSpeed = 0;
  double _dashCooldown = 0;
  double _dodgeRecharge = 0;
  double _springCooldown = 0;
  double _staffCooldown = 0;
  double _bombCooldown = 0;
  double get bombCooldown => _bombCooldown;
  double _openCooldown = 0;
  int _openUsedInRoom = 0;
  late final _block = _LiteBlock(
    lunar: hero == LiteHero.cavaliereLunare,
    fusedGuard: () => _hasSwordFusion(weapon, weaponFusion()),
    bonus: () =>
        (hero == LiteHero.brigantePet ? 20 + (level ~/ 5) * 60 : 0) +
        _power(LitePowerUp.ferroVivo).round() +
        _tctPaidBonus(LiteRestItem.impugnaturaDifensiva).round() +
        _permanent(LitePermanentUpgrade.resistenza),
  );
  int get maxBlockResistance => _block.capacity(weapon);
  double get blockResistance => _block.remaining(weapon);
  bool get blockExposed => _block.exposed;
  bool get blocking =>
      !finished && !hostDown && _night.stun <= 0 && !conditions.frozen && _block.active(weapon);
  LiteGuardVisual? get guardVisual => hostDown || finished
      ? null
      : _block.visual(weapon, blocking);

  void setBlocking(bool held) {
    if (isGhost()) {
      setGhostBodyBlock(held);
      return;
    }
    _block.held = held && !finished && !hostDown && !shopOpen &&
        _night.stun <= 0 && !conditions.frozen && _block.brokenFor <= 0 &&
        !briganteTrapMoving(0);
  }

  final _bandit = _LiteBanditSkills();
  double get openCooldown => _openCooldown;
  int get banditRounds => _bandit.rounds;
  bool get banditDodgeReady => _bandit.dodgeReady;
  double get banditPunchPose => _bandit.punchPose;
  double _springPose = 0;
  bool get springPunchActive => _springPose > 0;
  double get springPoseRemaining => _springPose;
  double get burstRemaining => _burstTime;
  Point<double> get burstDirection => _burstDirection;
  LiteActorFacing get playableFacing => LiteActorFacing.playable(
    stride: stride,
    aim: aim,
    dash: burstRemaining > 0 ? burstDirection : null,
    committedAttack: preparingAttack || attackCooldown > 0 || clashDashing
        ? weaponAim
        : null,
  );
  final stride = LiteStride();
  static double plagueDurationFor(int grade) =>
      (4 + .5 * (grade - 1)) * openPower;
  static const springRange = 4.2;
  static const springCooldown = 3.4;
  double _scrollCooldown = 0;
  double _plagueFormRemaining = 0;
  bool get plagueForm => _plagueFormRemaining > 0;
  double get plagueSeconds => _plagueFormRemaining;
  LiteMimicForm? _mimic;
  LiteMimicForm? get mimic => _mimic;
  int _arrows = bowCapacity;
  double _reloadRemaining = 0;
  _LiteRescue? _rescue;
  LiteRescueStatus? _rescueSnapshot;
  Point<double> _burstDirection = const Point(0, 0);
  Point<double> _strikeDirection = const Point(1, 0);
  Point<double> _lastMove = const Point(0, 0);
  String message = '';

  static const _spawn = Point<double>(4, 11);
  static const _playerRadius = .42;
  static const schemaVersion = 1;
  static const _fusedDropSaveVersion = 2;
  static const _campaignVersion = 3;
  static const lateStage = 13;
  static const veyrthStage = 23;
  static const _legacyFinalStage = 13;
  static const campaignRooms = 25;
  static const finalStage = campaignRooms - 1;
  static const secondActEntranceFloor = 11;

  int _lastStage = finalStage;
  bool _legacyVeyrthFinal = false;
  bool _legacyOrdinary23 = false;
  bool get isVeyrthArena =>
      stage == veyrthStage && !_legacyOrdinary23 ||
      isFinalFloor && _legacyVeyrthFinal;
  int get lastStage => _lastStage;
  bool get isFinalFloor => stage == lastStage;
  static const maxCoopPlayers = 6;
  static const finalBeamDuration = 6.0;
  static const finalBeamCoverSeconds = 2.5;
  static const finalSummonInterval = 3.0;
  static const finalSphereCount = 12;
  static const finalSphereWindup = .47;
  static const finalSphereRingRadius = .95;
  static const lifeHitProtection = 1.9;
  static const shieldHitProtection = lifeHitProtection / 2;

  double _postHitProtection(bool lostLife) {
    // TCT, scripted protection and existing checkpoint timers are unchanged.
    final life = _tctMatch == null
        ? difficulty._campaignLifeHitSeconds
        : lifeHitProtection;
    return lostLife ? life : life / 2;
  }

  static const combatImpactDuration = .86;
  static const shadowVeilDuration = 3.0;
  static const verdictRadius = 1.26;
  static const clashDashDuration = .26;
  static const _clashWindow = .10;
  static const bowRange = 10.0;
  static const bowCapacity = 12;
  static const reloadDuration = 1.2;
  static const rescueDuration = 1.2;
  static const rescueHitPause = .35;
  static const allyRescueWindow = 12.0;
  static const granSummonDuration = 12.0;
  static const maxSummonDuration = 18.0;
  static const granSummonCost = 5.0;
  static const openRecovery = 8.0;
  static const banditRifleCost = 4;
  static const _banditShield = 8.0;
  static const unlockScostubandito = 'scostubandito-oltre-il-forest-demon';
  static String heroUnlockKey(LiteHero hero) => hero == LiteHero.scostubandito
      ? unlockScostubandito
      : 'eroe-${hero.name}';
  static double normalLifeAtFloor(int floor) => _standardLifeAtFloor(floor);

  static int levelForExperience(int experience) {
    // A level n needs 45*n EXP, so the totals are triangular.
    return ((1 + sqrt(1 + 8 * max(0, experience) / 45)) / 2).floor();
  }

  static int openGradeFor(int level) => level >= 6
      ? 3
      : level >= 3
      ? 2
      : 1;
  static double openRecoveryFor(int grade) => openRecovery + 1 - grade;
  int get openGrade => openGradeFor(level);

  Set<LiteHero> unlockedHeroesFor(
    LiteHero playedHero, {
    String? guestAccount,
  }) => {
    if (guestAccount != null &&
        achievements.contains(
          LiteFauna._mechanicalChickenGuestKey(guestAccount),
        ))
      LiteHero.polloMeccanico,
    if (guestAccount != null &&
        achievements.contains(_vampirePactKey(guestAccount)))
      LiteHero.vampiro,
    if (guestAccount != null &&
        achievements.contains(_assassinGuestUnlockKey(guestAccount)))
      LiteHero.assassino,
    if (guestAccount != null &&
        achievements.contains(_fabbroUnlockKey(guestAccount)))
      LiteHero.fabbro,
    if (guestAccount != null && achievements.contains(_hiresUnlockFor(guestAccount)))
      LiteHero.hires,
    if (guestAccount != null &&
        achievements.contains(
          '${heroUnlockKey(LiteHero.brigantePet)}:$guestAccount',
        ))
      LiteHero.brigantePet,
    if (guestAccount != null)
      for (final wrong in LiteErrato.values)
        if (achievements.contains('${heroUnlockKey(wrong.hero)}:$guestAccount'))
          wrong.hero,
    if (guestAccount != null)
      for (final character in _individualCreatureHeroes)
        if (achievements.contains(
          _LiteFrontierCombat.unlockKey(character, guestAccount),
        ))
          character,
    for (final character in LiteHero.values)
      if (character != LiteHero.granScostumato &&
          (character != LiteHero.assassino || guestAccount == null) &&
          (character != LiteHero.brigantePet || guestAccount == null) &&
          (character != LiteHero.hires || guestAccount == null) &&
          (LiteErrato.forHero(character) == null || guestAccount == null) &&
          (character != LiteHero.polloMeccanico || guestAccount == null) &&
          (character != LiteHero.vampiro || guestAccount == null) &&
          (!_individualCreatureHeroes.contains(character) ||
              guestAccount == null) &&
          character.unlockHint != null &&
          achievements.contains(heroUnlockKey(character)))
        character,
    if (stage > 3 && !solarCampaign) LiteHero.luce,
    if (stage > 9 && !solarCampaign) LiteHero.ombra,
    if (victorious) LiteHero.veyrth,
    if (victorious && difficulty.index >= LiteDifficulty.facile.index)
      LiteHero.cavaliereLunare,
    if (slimeKills >= 10) LiteHero.slimeBlu,
    if (victorious && playedHero == LiteHero.scostubandito)
      LiteHero.granScostumato,
  };
  static const sigilFloors = [0, 3, 6, 9, 12, 13, 15, 18, 21, finalStage];
  static const staffShockRadius = 2.6;
  static const staffShockInterval = .86;
  static const staffShockSlow = .50;
  static const staffShockFlash = .16;
  static const rescueRadius = 1.8;
  static const rescueHealthFraction = .30;
  static const magicBonus = .15;
  static const healChance = .50;
  static const healFraction = .06;
  static const cloneFraction = .02;
  static const potionPrice = 12;
  static const weaponPrice = 28;
  static const posteaWeaponPrice = 42;
  static const dodgeUpgradePrice = 32;

  double get width => usesSuspendedFloor
      ? posteaOrganizationDiscovered
            ? LitePosteaOrganization._organizationWidth
            : hasFloorWings
            ? LiteFloorWings._floorWingsWidth
            : _farBossChamber
            ? (_compassChamberIndex == 2 ? 108 : 104)
            : usesSeed67Map || _expandedArea
            ? 84
            : 64
      : 34;
  double get monsterLifeMultiplier =>
      1 + (playerCount - 1) * difficulty.partyLifeStep;
  static int enemyLifeBonusAt(int floor, {bool late = true}) => floor < 3
      ? 0
      : 15 +
            (floor - 3) * 2 +
            (late && floor >= lateStage ? 24 + floor - lateStage : 0);
  static int enemyDamageBonusAt(int floor, {bool late = true}) =>
      floor < 3 ? 0 : 12 + (floor - 3) + (late && floor >= lateStage ? 14 : 0);
  static int arenaSpeedBonusAt(int floor) => max(0, floor ~/ 3) * 10;
  int get arenaSpeedBonus =>
      arenaSpeedBonusAt(
        inActTwo ? min(secondActEntranceFloor + 1, stage + actRoom) : stage,
      ) +
      (inThirdAct ? thirdRoom ~/ 3 * 5 : 0);

  double get arenaSpeed => 1 + arenaSpeedBonus / 100;

  double get _floorDamageScale =>
      1 + enemyDamageBonusAt(stage, late: !_legacyVeyrthFinal) / 100;
  static ({int life, int damage}) challengeBonus(
    int floor,
    LiteEnemyKind kind,
  ) {
    if (floor < 3) return (life: 0, damage: 0);
    if (kind == LiteEnemyKind.veyrth) return (life: 30, damage: 18);
    if (kind == LiteEnemyKind.arconte) return (life: 38, damage: 24);
    if (kind.boss) return (life: 25, damage: 15);
    if (kind.elite) return (life: 20, damage: 10);
    return (life: 0, damage: 0);
  }

  double _challengeDamageScale(LiteEnemyKind kind, {LiteEnemy? source}) {
    final floor = source == null ? stage : _rushOriginalFloor(source) ?? stage;
    final ratio = source == null ? 1 : _rushDamageRatio(source);
    return (1 + challengeBonus(floor, kind).damage / 100) *
        ratio *
        _seedEnemyScale;
  }

  final _fayrekFlights = <int, _FayrekFlight>{};
  final _ghosts = <int, _LiteGhostState>{};
  final _ghostPossessions = <int, _LiteGhostPossession>{};
  final _ghostVictories = <String>{};
  final _ghostProfileVictories = <int, Set<String>>{};
  final _companionCombatCues = <int, ({int enemy, double until})>{};
  bool get hostDown => hp <= 0 && playerCount > 1;
  double get height => usesExpandedSecretFloor
      ? LiteSecretAct._expandedHeight
      : usesSuspendedFloor
      ? (_compassChamberIndex == 4 ? 58 : 54)
      : 22;
  int _permanent(LitePermanentUpgrade upgrade) => _profileBonus(upgrade, null);
  double get maxHp =>
      (_mimic?.maxHp ??
          (_liteBaseLife +
                  (level - 1) * 10 +
                  _attributeGain(LiteAttribute.resilienza) *
                      LiteAttributes.resilienceMultiplier(level) +
                  _power(LitePowerUp.cuore) +
                  _permanent(LitePermanentUpgrade.vita)) *
              (plagueForm || _night.sanguine > 0 ? 2 : 1)) *
      supply._vampireLifeScale *
      supply._reysercthLifeScale *
      _assassinLifeScale(hero);
  double get maxOculum =>
      10.0 +
      (level - 1) * 2 +
      _attributeGain(LiteAttribute.oculum) +
      _permanent(LitePermanentUpgrade.oculum);
  double get weaponDamage => _damageFor(weapon);
  double get verdictDamage =>
      (6 + weaponDamage * .42 + (maxHp - 100) * .018) *
      difficulty.enemyStrength;
  double _weaponRangeScale([LiteCoopFighter? fighter]) =>
      (1 +
          _power(LitePowerUp.occhioLungo) +
          _tctPaidBonus(LiteRestItem.lenteGittata, fighter) +
          _profileBonus(LitePermanentUpgrade.portata, fighter) / 100) *
      attributeAttackReach(fighter) *
      (fighter?.supply ?? supply)._raysertchWeaponReach;

  double weaponReach(LiteWeapon item, [LiteCoopFighter? fighter]) =>
      item.range * _weaponRangeScale(fighter);

  static const _pickupRadius = .85;
  static const _baseObserPull = 1.0;
  static const _obserPullSpeed = 14.0;

  double obserPullRadius([LiteCoopFighter? fighter]) =>
      _baseObserPull +
      _power(LitePowerUp.irideVorace) +
      _profileBonus(LitePermanentUpgrade.richiamo, fighter) / 100;

  double _extraStartingShield([LiteCoopFighter? fighter]) =>
      _power(LitePowerUp.pelleRunica) +
      _profileBonus(LitePermanentUpgrade.scudo, fighter);

  int _profileBonus(LitePermanentUpgrade upgrade, LiteCoopFighter? fighter) =>
      ((fighter?.upgrades ?? upgrades)[upgrade] ?? 0) * upgrade.points;

  LiteCoopFighter? _coopFighterById(int? id) => id == null
      ? null
      : coopFighters.where((fighter) => fighter.id == id).firstOrNull;

  double _power(LitePowerUp power) =>
      power.valueAt(powerRank(power)) + _paidMarketPower(power);
  int powerRank(LitePowerUp power) => _powerRanks[power] ?? 0;
  Iterable<LitePowerUp> get powerOffers => _powerOffers;
  Iterable<LitePowerUp> get activePowers => _powerRanks.keys;

  bool choosePowerUp(LitePowerUp power) {
    final rank = powerRank(power);
    if (finished ||
        !_powerOffers.contains(power) ||
        rank >= LitePowerUp.maxRank) {
      return false;
    }
    _powerOffers.clear();
    _grantPower(power);
    return true;
  }

  void _grantPower(LitePowerUp power) {
    final rank = powerRank(power);
    final previousMax = maxHp;
    _powerRanks[power] = rank + 1;
    if (power == LitePowerUp.pelleRunica) {
      final gained = power.valueAt(rank + 1) - power.valueAt(rank);
      if (!hostDown) shield += gained;
      for (final fighter in coopFighters) {
        if (fighter.hp > 0) fighter.shield += gained;
      }
    }
    if (power == LitePowerUp.ferroVivo) {
      for (final fighter in coopFighters) {
        fighter._teamBlockBonus = _power(power).round();
      }
    }
    if (!hostDown) hp += maxHp - previousMax;
    message = '${power.label} · Grado ${rank + 1}/${LitePowerUp.maxRank}';
  }

  void _offerPowers() {
    final eligible = [
      for (final power in LitePowerUp.values)
        if ((playerCount == 1 || power.shared) &&
            powerRank(power) < LitePowerUp.maxRank)
          power,
    ];
    final themed = _featuredPower(biome, _trialEarned ? arenaTrial : null);
    // Loot and enemy behavior keep their own random sequence.
    final offerRng = _LiteRandom(
      seed ^ (stage + 1) * 8191 ^ thirdRoom * 283 ^ actRoom * 67,
    );
    _powerOffers.clear();
    final firstPowers = stage == 0 && campPatrols
        ? [
            themed,
            LitePowerUp.schegge,
            LitePowerUp.ferroVivo,
            LitePowerUp.occhioLungo,
          ]
        : [themed];
    for (final power in firstPowers) {
      if (eligible.remove(power)) _powerOffers.add(power);
      if (_powerOffers.length == 3) break;
    }
    while (eligible.isNotEmpty && _powerOffers.length < 3) {
      _powerOffers.add(eligible.removeAt(offerRng.nextInt(eligible.length)));
    }
  }

  int get restarts => difficulty.revives - livesRemaining;
  bool get intangible => _invulnerability > 1e-9;
  bool get clashDashing => _clashRemaining > 1e-9;
  bool get invulnerable =>
      intangible || _hitProtectionRemaining > 1e-9 || openProtects(0);
  double get hitProtectionRemaining => _hitProtectionRemaining;
  Iterable<LiteCombatImpact> get combatImpacts => _combatImpacts.where(
    (effect) => effect.target != LiteImpactTarget.defeat,
  );
  Iterable<LiteCombatImpact> get defeats => _combatImpacts.where(
    (effect) => effect.target == LiteImpactTarget.defeat,
  );
  bool get finished => dead || victorious;
  LiteEncounter get encounter => _encounterFor(stage);
  LiteBeam? get activeBeam => _activeBeam;

  Point<double> _veyrthBeamHeading(LiteEnemy boss) {
    final target = boss.attackTarget ?? _enemyAimFrom(boss.position);
    final heading = _unit(target - boss.position);
    return heading == const Point<double>(0, 0)
        ? const Point<double>(-1, 0)
        : heading;
  }

  Point<double> finalBeamPreviewEnd(LiteEnemy boss) {
    final direction = _veyrthBeamHeading(boss);
    var distance = _boundBeam(boss.position, direction);
    for (final wall in obstacles) {
      distance = min(
        distance,
        _beamCoverDistance(boss.position, direction, wall, distance),
      );
    }
    return boss.position + direction * distance;
  }

  static LiteEncounter encounterAt(int floor) => switch (floor) {
    0 || 6 || 12 || 18 => LiteEncounter.elite,
    3 || 9 || 15 || 21 || veyrthStage => LiteEncounter.boss,
    finalStage => LiteEncounter.finalBoss,
    _ => LiteEncounter.ordinary,
  };

  // Scripted final halls and the Solar route carry their own encounter rules.
  bool _usesFloorCycle(int floor) =>
      cyclicFloorEncounters &&
      !solarCampaign &&
      floor > 0 &&
      floor < lastStage &&
      floor != veyrthStage;

  LiteEncounter _encounterFor(int floor) => !_usesFloorCycle(floor)
      ? _encounterBeforeCycle(floor)
      : switch (floor % 3) {
          1 => LiteEncounter.elite,
          2 => LiteEncounter.miniBoss,
          _ => LiteEncounter.boss,
        };

  LiteEncounter _encounterBeforeCycle(int floor) {
    if (floor == lastStage) return LiteEncounter.finalBoss;
    if (floor == veyrthStage && _legacyOrdinary23)
      return LiteEncounter.ordinary;
    return encounterAt(floor);
  }

  bool get _inCyclicBaseArena =>
      _usesFloorCycle(stage) && !usesSubArena && !inSecretAct && !baghestFight;

  LiteThreatRank? get _floorPrincipalRank => !_inCyclicBaseArena
      ? null
      : switch (encounter) {
          LiteEncounter.elite => LiteThreatRank.elite,
          LiteEncounter.miniBoss => LiteThreatRank.miniBoss,
          _ => LiteThreatRank.boss,
        };

  List<LiteBiome> get routeBiomes =>
      LiteBiome.offers(seed ^ ((stage + 1) * 29063), avoid: biome);

  LiteFloorPreview? previewNextFloor(LiteBiome destination) {
    if (finished || stage >= lastStage) return null;
    final floor = stage + 1;
    final encounter = _encounterFor(floor);
    final bossArena =
        encounter == LiteEncounter.finalBoss || floor == veyrthStage;
    final trial = _trialFor(floor, destination);
    final count = bossArena ? 0 : _openingEnemyCount(floor, trial);
    final power = _featuredPower(destination, trial);
    return LiteFloorPreview(
      floor: floor,
      biome: destination,
      encounter: encounter,
      layout: _layoutFor(floor, destination),
      openingEnemies: count,
      openingReinforcements: !bossArena && _usesPartyOpening(floor, trial)
          ? _openingExtraKinds(destination, floor, count).length
          : 0,
      enemyKinds: List.unmodifiable({
        for (var i = 0; i < count; i++)
          i == _openingChampionSlot(floor, count)
              ? _chamberKind(floor)
              : _openingEnemyKind(destination, i, floor),
      }),
      special: _chamberKind(floor),
      rest: _hasRestAt(floor),
      featuredPower:
          encounter != LiteEncounter.finalBoss &&
              powerRank(power) < LitePowerUp.maxRank
          ? power
          : null,
      trial: trial,
    );
  }

  LitePowerUp _featuredPower(LiteBiome location, LiteArenaTrial? trial) =>
      trial?.power ??
      (playerCount > 1
          ? switch (location) {
              LiteBiome.campo => LitePowerUp.braci,
              LiteBiome.foresta || LiteBiome.dungeon => LitePowerUp.riflusso,
              LiteBiome.postea || LiteBiome.deserto => LitePowerUp.risonanza,
              LiteBiome.orea => LitePowerUp.riflusso,
            }
          : switch (location) {
              LiteBiome.campo => LitePowerUp.lama,
              LiteBiome.foresta => LitePowerUp.passo,
              LiteBiome.dungeon => LitePowerUp.cuore,
              LiteBiome.postea || LiteBiome.deserto => LitePowerUp.prisma,
              LiteBiome.orea => LitePowerUp.condotto,
            });

  LiteArenaTrial? _trialFor(int floor, LiteBiome destination) {
    if (floor < 2 || _encounterBeforeCycle(floor) != LiteEncounter.ordinary)
      return null;
    final roll = _LiteRandom(seed ^ (floor + 1) * 18751);
    if (roll.nextInt(LiteBiome.values.length) != destination.index) return null;
    return LiteArenaTrial.values[roll.nextInt(LiteArenaTrial.values.length)];
  }

  bool get _trialEarned =>
      arenaTrial != null &&
      (arenaTrial != LiteArenaTrial.caccia || time - _trialStart <= 40);

  LiteFloorLayout _layoutFor(int floor, LiteBiome location) =>
      floor == lastStage || floor == veyrthStage
      ? LiteFloorLayout.standard
      : location == LiteBiome.postea
      ? LiteFloorLayout.montaggio
      : LiteFloorLayout.values[(seed.abs() + floor * 2 + location.index) % 3];

  int _openingEnemyCount(int floor, LiteArenaTrial? trial) =>
      solarCampaign && floor == 8
      ? 6
      : min(7, 3 + floor ~/ 2) + (trial == LiteArenaTrial.battuta ? 2 : 0);

  int _openingChampionSlot(int floor, int count) {
    if (_encounterBeforeCycle(floor) != LiteEncounter.ordinary) return -1;
    return solarCampaign && floor == 8 ? 0 : count - 1;
  }

  bool _usesPartyOpening(int floor, LiteArenaTrial? trial) =>
      coopOpeningLifeBalance &&
      difficulty == LiteDifficulty.medio &&
      playerCount > 1 &&
      !solarCampaign &&
      !_seed67Challenge &&
      !(_seed67Map && floor == 0) &&
      trial == null;

  static bool _isOrdinaryOpeningKind(LiteEnemyKind kind) =>
      !kind.elite && !kind.boss && !kind.echo;

  List<LiteEnemyKind> _openingExtraKinds(
    LiteBiome location,
    int floor,
    int count,
  ) {
    if (!coopOpeningQuantityBalance) return const [];
    final champion = _openingChampionSlot(floor, count);
    final ordinary = [
      for (var index = 0; index < count; index++)
        if (index != champion)
          if (_openingEnemyKind(location, index, floor) case final kind
              when _isOrdinaryOpeningKind(kind))
            kind,
    ];
    if (ordinary.isEmpty) return const [];
    final factor = const [1.0, 1.25, 1.5, 1.75, 2.0, 2.25][playerCount - 1];
    final extra = (ordinary.length * factor).round() - ordinary.length;
    return [
      for (var index = 0; index < extra; index++)
        ordinary[index % ordinary.length],
    ];
  }

  LiteEnemyKind _openingEnemyKind(LiteBiome location, int order, int floor) {
    if (solarCampaign) {
      if (floor == 8) {
        if (order == 0) return LiteEnemyKind.custodeLunare;
        if (order <= 2) return LiteEnemyKind.eliteLunare;
        return LiteEnemyKind.guardiaLunare;
      }
      if (order == 0) return LiteEnemyKind.guardiaLunare;
      if (floor > 4 && order % 4 == 2) return LiteEnemyKind.eliteLunare;
      if (order % 4 == 3) return LiteEnemyKind.lupoLunare;
    }
    if (floor >= 2 &&
        order == 1 &&
        (location == LiteBiome.foresta || location == LiteBiome.orea)) {
      return LiteEnemyKind.bunnys;
    }
    return switch (location) {
      LiteBiome.campo => LiteEnemyKind.scostubandito,
      LiteBiome.foresta => switch (order % 4) {
        1 when floor < 2 => LiteEnemyKind.moscaCampana,
        2 => LiteEnemyKind.moscaCampana,
        3 => LiteEnemyKind.slime,
        _ => LiteEnemyKind.babyForestDemon,
      },
      LiteBiome.dungeon => switch (order % 3) {
        1 when floor >= 2 => LiteEnemyKind.pustryth,
        2 when floor >= 4 => LiteEnemyKind.golemCarne,
        2 when floor > 0 => LiteEnemyKind.gablyn,
        _ => LiteEnemyKind.slime,
      },
      LiteBiome.deserto => LiteEnemyKind.rasvyr,
      LiteBiome.orea => LiteEnemyKind.orbryx,
      LiteBiome.postea =>
        order.isEven ? LiteEnemyKind.ragnoSaldatore : LiteEnemyKind.dronePostea,
    };
  }

  bool get finalBossTangible {
    var bossAlive = false;
    for (final enemy in enemies) {
      if (enemy.hp <= 0) continue;
      if (enemy.kind == LiteEnemyKind.minionVeyrth) return false;
      if (enemy.kind == LiteEnemyKind.veyrth) bossAlive = true;
    }
    return bossAlive;
  }

  LiteFinalBossPhase get finalBossPhase {
    if (victorious) return LiteFinalBossPhase.defeated;
    if (dead ||
        !isVeyrthArena ||
        !enemies.any(
          (enemy) => enemy.kind == LiteEnemyKind.veyrth && enemy.hp > 0,
        )) {
      return LiteFinalBossPhase.inactive;
    }
    final tangible = finalBossTangible;
    return _activeBeam == null
        ? (tangible
              ? LiteFinalBossPhase.tangible
              : LiteFinalBossPhase.intangible)
        : (tangible
              ? LiteFinalBossPhase.beamTangible
              : LiteFinalBossPhase.beamIntangible);
  }

  bool get preparingAttack => _windup > 0;
  Point<double> get weaponAim =>
      clashDashing || _attackCooldown > 0 ? _strikeDirection : aim;
  bool get isMoving => stride.speed > .03 || _burstTime > 0;
  double get attackCooldown => _attackCooldown;
  int get arrows => _arrows;
  bool get reloading => _reloadRemaining > 0;
  bool get rescuing => _rescue != null;
  bool get reloadingDuringRescue => _rescue?.reload ?? false;
  bool get rescueInterrupted => (_rescue?.pause ?? 0) > 0;
  double get rescueProgress => (_rescue?.elapsed ?? 0) / rescueDuration;
  LiteRescueStatus? get rescueStatus => _rescue?.status ?? _rescueSnapshot;
  LiteClone? get fallenAllyNearby => _nearbyRescueTarget(null)?.ally;

  bool canRescueNearby([LiteCoopFighter? fighter]) =>
      !finished &&
      !shopOpen &&
      (fighter == null ? !hostDown : fighter.hp > 0) &&
      _nearbyRescueTarget(fighter) != null;

  _RescueTarget? _nearbyRescueTarget(LiteCoopFighter? fighter) {
    final from = fighter?.position ?? position;
    _RescueTarget? nearest;
    var nearestDistance = rescueRadius * rescueRadius;
    void consider(LiteClone? ally, Point<double> at) {
      final distance = _distanceSquared(from, at);
      if (distance > nearestDistance || _lineBlocked(from, at)) return;
      nearestDistance = distance;
      nearest = (ally: ally);
    }

    for (final ally in clones) {
      if (ally.down) consider(ally, ally.position);
    }
    for (final ally in coopFighters) {
      if (ally != fighter && ally.hp <= 0 && ally.connected && !isGhost(ally)) {
        consider(ally, ally.position);
      }
    }
    if (fighter != null && hostDown && !isGhost()) consider(null, position);
    return nearest;
  }

  bool get canOpenShop =>
      !finished &&
      canActAsFighter() &&
      !inActTwo &&
      !inThirdAct &&
      !inSolarDungeon &&
      !inDesertEye &&
      !inBanditEscape &&
      !restHub &&
      (stageClear || !usesExplorableFloor && campPatrols && stage == 0) &&
      _distance(position, shopPosition) < 2;
  bool get _hasPortalDestination =>
      inDesertEye ||
      (inSecretAct
          ? secretDepth < LiteSecretAct.stageCount
          : inThirdAct
          ? thirdRoom < LiteThirdAct.rooms.length
          : stage < lastStage);

  bool get hasPortalNearby =>
      !finished &&
      _hasPortalDestination &&
      (inBanditEscape ? banditEscapeExit : stageClear) &&
      _distance(position, portalPosition) < 2;
  bool get canHostUsePortal => hostDown && !hasControlledGhostBody()
      ? coopPortalOpen &&
            coopFighters.any(
              (fighter) =>
                  fighter.connected &&
                  canActAsFighter(fighter) &&
                  _distance(fighter.position, portalPosition) < 2.2,
            )
      : hasPortalNearby;

  bool get coopPortalOpen =>
      !finished &&
      (inBanditEscape ? banditEscapeExit : stageClear) &&
      _hasPortalDestination &&
      !shopOpen;
  bool get usesSubArena =>
      restHub ||
      inActTwo ||
      inThirdAct ||
      inSolarDungeon ||
      goblinCamp ||
      inDesertEye ||
      inBanditEscape;
  final Set<String> _openCombatRooms = {};
  int? _activeLusierAttack;
  static const double openPower = 3;
  static const int openRecoveryRooms = 2;

  int openRoomsRemaining([LiteCoopFighter? fighter]) {
    final used = fighter?._openUsedInRoom ?? _openUsedInRoom;
    if (used == 0) return 0;
    final visits =
        _openCombatRooms.length +
        (!restHub &&
                desertEyeOutcome?.positive != true &&
                !_openCombatRooms.contains(inputArena)
            ? 1
            : 0);
    return (used + openRecoveryRooms + 1 - visits).clamp(0, openRecoveryRooms);
  }

  void _registerOpenRoom() {
    if (restHub ||
        desertEyeOutcome?.positive == true ||
        !_openCombatRooms.add(inputArena))
      return;
    _openCooldown = 0;
    supply._treasureBuffs.rechargeWard();
    for (final fighter in coopFighters) {
      fighter._openCooldown = 0;
      fighter.supply._treasureBuffs.rechargeWard();
    }
  }

  String get inputArena => [
    stage,
    if (restHub) 'rest',
    if (solarPhase != null) solarPhase!.name,
    if (realm != null) ...[realm!.name, actRoom],
    if (inThirdAct) ...['atto-iii', thirdRoom],
    if (inSecretAct) ...['secret', secretDepth],
    if (goblinCamp) 'goblin',
    if (inDesertEye) 'occhio-divoratore',
    if (inBanditEscape) ...['fuga-banditi', banditEscapeRoom],
  ].join(':');
  Point<double> get portalPosition =>
      secretFloor?._exit ??
      (usesSeed67Map
          ? LiteFloorExploration._seed67Portal
          : _compassChamber != null
          ? _compassChamber!.center + const Point<double>(2.8, 0)
          : _farBossChamber
          ? const Point(100.7, 27)
          : _expandedArea
          ? const Point(79.2, 27)
          : usesSuspendedFloor
          ? const Point(58.5, 27)
          : const Point(30, 11));
  Point<double> get shopPosition => usesSeed67Map
      ? LiteFloorExploration._seed67Merchant
      : _hasRoutedFloor
      ? const Point(16.8, 23.8)
      : floorPoint(const Point(5, 5));
  Point<double> get restPosition => usesSeed67Map
      ? const Point(22, 35.6)
      : floorPoint(const Point(5, 16));
  bool _hasRestAt(int floor) => floor < lastStage && floor % 3 == 0;
  bool get hasRest =>
      restHub ||
      (inThirdAct
          ? thirdRoom < LiteThirdAct.rooms.length && thirdRoom % 3 == 0
          : !inActTwo && !inSolarDungeon && !inDesertEye && _hasRestAt(stage));
  bool get canRest => canUseRest();

  double get restLifeFraction =>
      _tctMatch == null ? difficulty._genericRecovery.rest : .50;

  bool canUseRest([LiteCoopFighter? fighter]) =>
      canUseAnnexArenaGate(fighter) ||
      stageClear &&
          hasRest &&
          !finished &&
          (fighter == null
              ? !restUsed && canActAsFighter()
              : !fighter.restUsed && canActAsFighter(fighter) && fighter.connected) &&
          (fighter?.position ?? position).distanceTo(restPosition) < 2;

  void _recoverAfterLevelUp([LiteCoopFighter? fighter]) {
    if (!canActAsFighter(fighter)) return;
    final maximum = _controlledGhostBody(fighter?.id ?? 0)?.maxHp ??
        fighter?.maxHp ?? maxHp;
    _healFighter(maximum * .25, fighter);
    if (fighter == null) {
      oculum = maxOculum;
    } else {
      fighter.oculum = fighter.maxOculum;
    }
  }

  void _grantCoopExperience(LiteCoopFighter fighter, int experience) {
    final oldLevel = fighter.level;
    fighter.experience += experience;
    if (fighter.level > oldLevel) _recoverAfterLevelUp(fighter);
  }

  void _healFighter(double amount, [LiteCoopFighter? fighter]) {
    final body = _controlledGhostBody(fighter?.id ?? 0);
    final previous = body?.hp ?? fighter?.hp ?? hp;
    final maximum = body?.maxHp ?? fighter?.maxHp ?? maxHp;
    if (previous <= 0 || amount <= 0) return;
    final after = min(maximum, previous + amount);
    if (body != null) {
      body.hp = after;
    } else if (fighter == null) {
      hp = after;
    } else {
      fighter.hp = after;
    }
    final shared = (after - previous) * .30;
    if (shared <= 0) return;
    for (final companion in clones) {
      if (companion.ownerId == (fighter?.id ?? 0) &&
          companion.companion != null &&
          companion.hp > 0) {
        companion.hp = min(companion.maxHp, companion.hp + shared);
      }
    }
  }

  final _pocketWatch = _LitePocketWatch();
  final _briganteGuardWaves = <LiteBriganteGuardWave>[];
  final _briganteDaggers = <int, LiteBriganteDagger>{};
  final _daggerDeceivedEnemies = <int>{};
  final _openedFloorChests = <String, int>{};
  final _takenLooseProps = <String, int>{};
  final _heldLooseProps = <int, _LiteHeldProp>{};
  String? _loosePropLayoutKey;
  List<LiteLooseProp> _loosePropLayout = const [];
  String? _floorTrapArena;
  String? _briganteTrapArena;
  final _briganteTrapRooms = <(int, LiteMapSector)>{};
  final _briganteTrapRescues = <int, LiteBriganteTrapRescue>{};
  final _floorTrapEruptions = <int, _LiteFloorEruption>{};
  final _floorTrapEnemyHits = <int, Set<int>>{};

  bool useRest([LiteCoopFighter? fighter]) {
    if (_useAnnexArenaGate(fighter)) return true;
    if (openVampireCoffin(fighter) ||
        recruitWildPet(fighter) ||
        openFloorChest(fighter) ||
        useFieldEvent(fighter)) {
      return true;
    }
    if (!canUseRest(fighter)) return pickUpLooseRock(fighter);
    final maximum = _controlledGhostBody(fighter?.id ?? 0)?.maxHp ??
        fighter?.maxHp ?? maxHp;
    final lifeFraction = restLifeFraction;
    _healFighter(maximum * lifeFraction, fighter);
    if (fighter != null) {
      fighter
        ..restUsed = true
        ..oculum = min(
          fighter.maxOculum,
          fighter.oculum + fighter.maxOculum * .25,
        );
      return true;
    }
    restUsed = true;
    oculum = min(maxOculum, oculum + maxOculum * .25);
    message = 'Ristoro · Fino al ${(lifeFraction * 100).round()}% della Vita e al 25% di Oculum.';
    return true;
  }

  Iterable<LiteWeapon> get shopWeapons => shopWeaponsFor(biome);

  static Iterable<LiteWeapon> shopWeaponsFor(LiteBiome biome) =>
      biome == LiteBiome.postea
      ? LiteWeapon.values.where(
          (weapon) =>
              !weapon.isMilestone &&
              !weapon.isBossLoot &&
              weapon != LiteWeapon.fucileScostubandito &&
              weapon != LiteWeapon.armamentoNaturale,
        )
      : LiteWeapon.starters;

  int priceForWeapon(LiteWeapon item) =>
      campPatrols && stage == 0 && !stageClear && item == LiteWeapon.spadaScudo
      ? 12
      : standardWeaponPrice(item);

  static int standardWeaponPrice(LiteWeapon item) =>
      item.isPostea ? posteaWeaponPrice : weaponPrice;

  bool canBuyWeapon(LiteWeapon item) =>
      !hero.bodyOnly &&
      hero != LiteHero.doppelganger &&
      shopOpen &&
      shopWeapons.contains(item) &&
      obser >= priceForWeapon(item) &&
      !ownedWeapons.contains(item);

  static const secretCache = Point<double>(5.5, 1.8);
  Point<double> get secretCachePosition => switch (hiddenTreasureRoute) {
    final route? => _treasureChest(route),
    null => floorPoint(secretCache),
  };
  String get _secretRoomKey =>
      'sala-segreta:${inActTwo || inThirdAct || inSecretAct ? inputArena : stage}';
  bool get secretRoomRevealed =>
      !restHub && !inSolarDungeon && achievements.contains(_secretRoomKey);

  bool get hasSecretRoom =>
      !restHub && !inSolarDungeon && !goblinCamp &&
      !inDesertEye && !inBanditEscape;

  bool get _legacyHasSecretRoom {
    if (inThirdAct) {
      final index = thirdRoom - 1;
      return index % 6 == _secretSlot(57199, index ~/ 6, 6);
    }
    if (inActTwo) {
      return actRoom - 1 ==
          _secretSlot(12163, realm!.index, LiteSecondAct.actTwoRooms);
    }
    if (isFinalFloor) return false;
    final group = stage ~/ 6;
    final roomCount = min(6, lastStage - group * 6);
    return stage % 6 == _secretSlot(41507, group, roomCount);
  }

  int _secretSlot(int salt, int group, int count) {
    final roll = _LiteRandom(seed ^ ((group + 1) * salt))
      ..nextDouble()
      ..nextDouble();
    return roll.nextInt(count);
  }

  void _placeSecretRoom({bool refreshRadar = true}) {
    if (hasSecretRoom &&
        !secretRoomRevealed &&
        hiddenTreasureRoute == null &&
        !obstacles.any((wall) => wall.secretGate) &&
        !_placeHiddenTreasure()) {
      final shift = floorPoint(const Point<double>(0, 0));
      obstacles.addAll([
        LiteObstacle(3.0 + shift.x, shift.y, .6, 4.2),
        LiteObstacle(7.4 + shift.x, shift.y, .6, 4.2),
        LiteObstacle(
          3.6 + shift.x,
          3.6 + shift.y,
          3.8,
          .6,
          breakable: true,
          secretGate: true,
          hp: 22,
        ),
      ]);
    }
    if (refreshRadar) _refreshSecretRadar();
  }

  void _clearArenaActions({bool preserveCrossingDashes = false}) {
    _leaveAllExpansionArenas();
    _fayrekFlights.clear();
    _companionCombatCues.clear();
    _allyTrades.clear();
    _clownHammerSwings.clear();
    _stareyesWaves.clear();
    _nature.leaveRoom();
    _openScenes.clear();
    _idleFor.clear();
    _iceChill.clear();
    _shadowRays.clear();
    _solrelMarks.clear();
    _divoramituFields.clear();
    for (final clone in clones) {
      if (clone is LiteCoopFighter && clone.hired) {
        clone
          .._dashRemaining = 0
          .._windup = 0
          .._springPose = 0
          .._strike = const Point(0, 0)
          .._weaponReleasedAt = null
          ..firing = false;
      }
      clone._burrowDestination = null;
      clone._burrowTime = 0;
      clone._escortLanding = null;
      _stopPetDash(clone);
      if (clone.capturedMonster != null) {
        clone
          .._capturedAttackTarget = null
          .._capturedAttackMark = null
          .._preparingPose = 0;
      }
    }
    clones.removeWhere(
      (companion) =>
          companion.assassinDecoy ||
          companion.companion == LiteCompanion.diavoloAlleato ||
          companion.hp <= 0 && companion._revivalEyeCorpseArena != null,
    );
    if (!preserveCrossingDashes) {
      _dashLandings.clear();
      _freeDashOrigins.clear();
    }
    _briganteTrapRescues.clear();
    _burstTraces.removeWhere((id, _) => !_dashLandings.containsKey(id));
    if (!_dashLandings.containsKey(0)) _burstTime = 0;
    _clashRemaining = _windup = _springPose = 0;
    setAttackHeld(false);
    _weaponReleasedAt = _secondBladeReleasedAt = _rescuedAt = null;
    _lastMove = const Point(0, 0);
    _block.held = false;
    endRescue();
    for (final fighter in coopFighters) {
      if (!_dashLandings.containsKey(fighter.id)) fighter._dashRemaining = 0;
      fighter
        .._windup = 0
        .._clashRemaining = 0
        .._assassinSideBlade = 0
        .._springPose = 0
        .._weaponReleasedAt = null
        .._rescuedAt = null
        ..movement = const Point(0, 0)
        ..firing = false
        .._attackHeld = false
        .._block.held = false;
      endRescue(fighter);
    }
  }

  void _startStage() {
    _clearArenaActions();
    _baghestEncounter = null;
    _redGrips.clear();
    _arenaEventStart = time;
    if (stage > 0 && supply.fed(LiteRestItem.spiedino, stage)) {
      _block.recover(weapon, 18);
    }
    for (final fighter in coopFighters) {
      if (fighter.supply.fed(LiteRestItem.spiedino, stage)) {
        fighter._block.recover(fighter.weapon, 18);
      }
    }
    restHub = false;
    solarPhase = null;
    solarStairs = null;
    realm = null;
    actRoom = 0;
    supply._foodUntil.removeWhere((_, until) => until < stage);
    _goblinWave = 0;
    _registerOpenRoom();
    enemies.clear();
    fauna.clear();
    _chickenTrial.clear();
    projectiles.clear();
    groundShots.clear();
    _combatImpacts.clear();
    _briganteGuardWaves.clear();
    _briganteDaggers.clear();
    _daggerDeceivedEnemies.clear();
    _pocketWatch.clear();
    _powerOffers.clear();
    _hitProtectionRemaining = 0;
    loot.clear();
    obstacles.clear();
    quests.clear();
    _optionalMissions.clear();
    _prepareRoutedFloor();
    final arrival = _floorSpawn;
    position = arrival;
    stride._reset();
    _activeBeam = null;
    _finalBossDefeated = false;
    aim = const Point(1, 0);
    clones.removeWhere(
      (clone) =>
          clone.expiresAfter != null ||
          clone.companion == LiteCompanion.lupoAlleato,
    );
    for (final clone in clones) {
      clone.position = arrival + const Point<double>(0, 1.15);
      clone.stride._reset();
      clone._swing = 0;
      clone._preparingPose = 0;
    }
    for (var i = 0; i < coopFighters.length; i++) {
      final fighter = coopFighters[i];
      fighter.position = _coopSpawn(i);
      fighter.stride._reset();
      if (fighter.hp <= 0 &&
          !isSpectating(fighter) &&
          !isGhost(fighter) &&
          !_revivalTokenPending(fighter)) {
        fighter.hp = fighter.maxHp * .3;
        _downedCoopDeadlines.remove(fighter.id);
      }
      fighter._bandit.shieldRecovered = false;
      fighter.restUsed = false;
      fighter.supply._foodUntil.removeWhere((_, until) => until < stage);
      fighter.shield =
          _startingShield(fighter.hero, fighter.weapon) +
          _extraStartingShield(fighter) +
          fighter.supply.rank(LiteRestItem.bastione) * 9;
    }
    if (hostDown && !isSpectating() && !isGhost() && !_revivalTokenPending()) {
      hp = maxHp * .3;
      _downedCoopDeadlines.remove(0);
    }
    stageClear = eliteDefeated = _eliteReleased = shopOpen = false;
    restUsed = false;
    _attackCooldown = 0;
    _bandit.shieldRecovered = false;
    shield =
        _startingShield(hero, weapon) +
        _extraStartingShield() +
        (_power(LitePowerUp.cuore) / 3).ceil() +
        supply.rank(LiteRestItem.bastione) * 9;
    floorLayout = _layoutFor(stage, biome);
    arenaTrial = _trialFor(stage, biome);
    _trialStart = time;
    _openFloorMap();
    if (isVeyrthArena || isFinalFloor) {
      _startBossArena(_specialKind(stage));
      return;
    }
    if (usesExplorableFloor) {
      _placeDistantExplorationMerchant();
      _stockExplorationCache();
      if (explorationMerchant == LiteRestStation.merchant) {
        _placeShopAmphorae(restStationPoint(LiteRestStation.merchant));
      }
    } else {
      _placeStandardCover();
      if (!usesSubArena) _placeShopAmphorae(shopPosition);
    }
    _placeSecretRoom();
    _placeFieldEvent();
    final count = _openingEnemyCount(stage, arenaTrial);
    // This first balance pass is limited to the ordinary opening wave.
    // The admitted count is fixed before generation, across disconnects.
    final openingPartyLife =
        !usesSubArena && _usesPartyOpening(stage, arenaTrial)
        ? const [1.0, 2.3, 3.6, 5.0, 6.4, 7.8][playerCount - 1]
        : null;
    final formation = stage >= 3 ? floorLayout.index % 3 : 0;
    final chamberIndex = _openingChampionSlot(stage, count);
    final spaceOpeningFormation =
        openingPartyLife != null ||
        (cyclicFloorEncounters &&
            !usesSubArena &&
            !solarCampaign &&
            !usesSeed67Map &&
            arenaTrial == null);
    final openingFormation = <LiteEnemy>[];
    for (var i = 0; i < count; i++) {
      final lane = 4.5 + 12.5 * (i / max(1, count - 1));
      final y = stage == 0 ? lane : lane + (_rng.nextDouble() - .5) * 2.1;
      final kind = i == chamberIndex
          ? _chamberKind(stage)
          : _openingEnemyKind(biome, i, stage);
      final column = switch (formation) {
        1 => i.isEven ? 19.0 : 25.5,
        2 => 21.0 + (1 - (y - 11).abs() / 7) * 4,
        _ => 19.0,
      };
      final spread = formation == 0 ? 7.0 : 1.5;
      final roll = _rng.nextDouble();
      final candidate = usesSeed67Map
          ? Point(72 + roll * 4.4, 29.5 + (y - 4.5) * .62)
          : _deepChamber
          ? _bossHallPoint(Point(15.5 + roll * 10, y))
          : _expandedArea
          ? _placeByChamber(Point(53.9 + roll * 3.3, 22.65 + (y - 4.5) * .65))
          : usesExplorableFloor
          ? floorPoint(Point(26.5 + roll * 5.5, y))
          : Point(column + roll * spread, y);
      final ordinary = i != chamberIndex && _isOrdinaryOpeningKind(kind);
      final enemy = _spawnEnemy(
        kind,
        campPatrols && stage == 0 && i == 0 && !usesSeed67Map
            ? usesExplorableFloor
                  ? floorPoint(const Point(12.3, 5.4))
                  : const Point(12.3, 13.15)
            : i == chamberIndex
            ? chamberCenter
            : candidate,
        partyLifeMultiplier: ordinary ? openingPartyLife : null,
      );
      if (spaceOpeningFormation &&
          i != chamberIndex &&
          !kind.boss &&
          !kind.echo) {
        openingFormation.add(enemy);
      }
      enemy
        .._floorOpeningEnemy = _usesFloorCycle(stage)
        .._openingPartyAttack =
            ordinary && openingPartyLife != null && coopOpeningDamageBalance;
      if (i == chamberIndex) {
        _seatChampion(enemy, floorPrincipalRank: _floorPrincipalRank);
        if (enemy._floorPrincipalRank != null) _eliteReleased = true;
      }
    }
    // The full wave is in place, including the reserved chamber champion.
    // Separate bodies without re-rolling the encounter or changing its count.
    for (final enemy in openingFormation.reversed) {
      _separateOpeningOverlap(enemy);
    }
    var reinforced = 0;
    if (openingPartyLife != null && coopOpeningQuantityBalance) {
      final anchors = [
        for (final (index, enemy) in openingFormation.indexed)
          if (index != 0 || stage != 0 || !campPatrols) enemy.position,
      ];
      for (final kind in _openingExtraKinds(biome, stage, count)) {
        for (var index = 0; index < anchors.length; index++) {
          final anchor = anchors[(reinforced + index) % anchors.length];
          final site = _clearOpeningPoint(anchor, kind.radius);
          if (site == null) continue;
          _spawnEnemy(kind, site, partyLifeMultiplier: openingPartyLife)
            .._floorOpeningEnemy = _usesFloorCycle(stage)
            .._openingPartyAttack = coopOpeningDamageBalance;
          reinforced++;
          break;
        }
      }
    }
    quests.addAll([
      LiteQuest(
        'p$stage:${biome.name}:prima-ondata',
        'Supera la prima ondata',
        count + reinforced,
        4,
      ),
      LiteQuest('p$stage:${biome.name}:bottino', 'Raccogli il bottino', 2, 6),
      LiteQuest(
        'p$stage:${biome.name}:conquista',
        switch (encounter) {
          LiteEncounter.elite => 'Abbatti l’élite',
          LiteEncounter.miniBoss => 'Sconfiggi il mini-boss',
          LiteEncounter.boss when _usesFloorCycle(stage) =>
            'Sconfiggi ${_specialKind(stage).label}',
          LiteEncounter.boss => 'Sconfiggi il riflesso',
          _ => 'Conquista il piano',
        },
        1,
        20,
        major: true,
      ),
    ]);
    _placeBushAmbush();
    _populateFauna();
    _syncLunarWolves();
    _placeSolarGate();
    _optionalMissions.add(
      LiteQuest('fauna-$stage', 'Passa oltre lasciando intatta la fauna', 1, 8),
    );
    if (obstacles.any((wall) => wall.solarGate)) {
      _optionalMissions.add(
        LiteQuest(
          'scale-$stage',
          'Scopri il passaggio sotto il riparo frangibile',
          1,
          10,
        ),
      );
    }
    if (solarCampaign) {
      _optionalMissions.add(
        LiteQuest(
          'lunare-$stage',
          'Assorbi tre attacchi dietro al blocco',
          3,
          12,
        ),
      );
    }
    final layout = floorLayout.label;
    message =
        'Piano $stage · ${biome.label}${layout.isEmpty ? '' : ' · $layout'}'
        '${arenaTrial == null ? '' : ' · ${arenaTrial!.label}'}';
    if (solarCampaign) {
      message = stage == 8
          ? 'Assedio lunare · Custode, due Elité e tre Guardie.'
          : 'Campagna del Sole · $message · Pattuglie lunari e mostri locali.';
    }
  }

  void _separateOpeningOverlap(LiteEnemy enemy) {
    final position = _clearOpeningPoint(
      enemy.position,
      enemy.radius,
      moving: enemy,
    );
    if (position == null || position == enemy.position) return;
    enemy
      ..position = position
      ..guard = null;
    _setEnemyPerception(enemy);
  }

  Point<double>? _clearOpeningPoint(
    Point<double> origin,
    double radius, {
    LiteEnemy? moving,
  }) {
    bool overlaps(Point<double> at) => enemies.any(
      (other) =>
          !identical(other, moving) &&
          _distanceSquared(at, other.position) < _square(radius + other.radius),
    );
    if (_blocked(origin, radius)) return null;
    if (!overlaps(origin)) return origin;

    final slab = usesSuspendedFloor
        ? suspendedPlatforms
            .where((platform) => !platform.bridge && platform.contains(origin))
            .firstOrNull
        : null;
    for (var ring = 1; ring <= 12; ring++) {
      final reach = ring * .3;
      for (var spoke = 0; spoke < 16; spoke++) {
        final angle = spoke * pi / 8;
        final at = origin + Point(cos(angle), sin(angle)) * reach;
        if (slab != null && !slab.contains(at) ||
            overlaps(at) ||
            _blocked(at, radius) ||
            _lineBlocked(origin, at, radius: radius)) {
          continue;
        }
        return at;
      }
    }
    return null;
  }

  void _placeStandardCover() {
    if (biome == LiteBiome.campo) {
      obstacles.addAll([
        LiteObstacle(11, 4 + _rng.nextDouble(), 2.1, 2.2),
        LiteObstacle(15.5, 14 + _rng.nextDouble(), 2.6, 1.8),
        LiteObstacle(22, 7, 2.4, 2.1, breakable: true),
        LiteObstacle(25, 16, 3, 1.2),
      ]);
    } else if (biome == LiteBiome.foresta) {
      obstacles.addAll([
        LiteObstacle(8, 3 + _rng.nextDouble(), 2.4, 3.2),
        LiteObstacle(11, 14.5 + _rng.nextDouble(), 2.1, 3.6),
        LiteObstacle(18, 16.5, 2.8, 2.1, breakable: true),
        LiteObstacle(27, 4, 2.8, 3.4),
      ]);
    } else if (biome == LiteBiome.dungeon) {
      obstacles.addAll([
        LiteObstacle(
          11,
          1,
          1.3,
          mapHasShortcut ? 3.4 : 7.2,
          fixedMap: mapHasShortcut,
        ),
        if (mapHasShortcut) LiteObstacle(11, 6.74, 1.3, 1.46, fixedMap: true),
        LiteObstacle(11, 14, 1.3, 7),
        LiteObstacle(18, 9.5, 3, 2.7),
        LiteObstacle(25, 1, 1.25, 6.8),
        LiteObstacle(25, 14, 1.25, 7),
        LiteObstacle(22, 15 + _rng.nextDouble(), 1.4, 2.5, breakable: true),
      ]);
    } else if (biome == LiteBiome.deserto) {
      obstacles.addAll([
        LiteObstacle(8.2, 3.1, 2.8, 2.2),
        LiteObstacle(13.5, 14.6, 2.3, 3.0),
        LiteObstacle(18.2, 6.3, 3.0, 2.5, breakable: true),
        LiteObstacle(25.6, 11.3, 2.5, 3.4, breakable: true),
      ]);
    } else if (biome == LiteBiome.orea) {
      obstacles.addAll([
        LiteObstacle(8.7, 5.0, 2.6, 2.2, breakable: true),
        LiteObstacle(10.8, 14.2, 3.0, 2.9),
        LiteObstacle(19.1, 10.2, 3.5, 2.1, breakable: true),
        LiteObstacle(25.0, 3.5, 2.8, 2.5),
        LiteObstacle(25.5, 16.2, 2.2, 2.3),
      ]);
    } else {
      // The service corridor stays open between the foundry's press housings.
      obstacles.addAll([
        LiteObstacle(8.8, 2.0, 4.2, 4.5),
        LiteObstacle(8.8, 15.6, 4.2, 4.4),
        LiteObstacle(15.1, 5.1 + _rng.nextDouble(), 2.3, 2.8, breakable: true),
        LiteObstacle(17.5, 14.2, 3.1, 2.8, breakable: true),
        LiteObstacle(23.6, 1.8, 3.3, 3.2),
        LiteObstacle(26.9, 15.1, 1.7, 4.2),
      ]);
    }
    if (stage > 0) _varyFloorCover();
    _placeLayoutCover();
  }

  void _placeLayoutCover() {
    switch (floorLayout) {
      case LiteFloorLayout.standard:
        return;
      case LiteFloorLayout.traversata:
        obstacles.addAll([
          LiteObstacle(13, 6.6, 1.1, 3.1),
          LiteObstacle(21, 12.3, 1.3, 3.7, breakable: true),
        ]);
      case LiteFloorLayout.cerchio:
        obstacles.addAll([
          LiteObstacle(13.4, 10.5, 1.35, 1.7, breakable: true),
          LiteObstacle(19.5, 5.4, 1.6, 1.55, breakable: true),
          LiteObstacle(23.1, 11.4, 1.35, 1.8, breakable: true),
        ]);
      case LiteFloorLayout.montaggio:
        obstacles.addAll([
          LiteObstacle(12.3, 8.1, 1.25, 1.45, breakable: true),
          LiteObstacle(20.5, 12.2, 1.7, 1.52, breakable: true),
          LiteObstacle(25.2, 7.8, 1.25, 1.6, breakable: true),
        ]);
    }
  }

  void _varyFloorCover() {
    final old = List<LiteObstacle>.of(obstacles);
    final delta = (_rng.nextDouble() - .5) * (1.3 + stage * .15);
    obstacles.clear();
    for (var i = 0; i < old.length; i++) {
      final cover = old[i];
      if (cover.fixedMap || cover.mapShortcut) {
        obstacles.add(cover);
        continue;
      }
      final left = (cover.left + (i.isEven ? delta : -delta)).clamp(
        7.1,
        width - cover.width - 2.2,
      );
      final top = stage.isOdd ? height - cover.top - cover.height : cover.top;
      obstacles.add(
        LiteObstacle(
          left,
          top,
          cover.width,
          cover.height,
          breakable: cover.breakable,
          hp: cover.hp,
        ),
      );
    }
    obstacles.add(
      LiteObstacle(
        8.8 + _rng.nextDouble() * 3.2,
        stage.isEven ? 7.45 : 12.75,
        1.05,
        1.3,
        breakable: true,
      ),
    );
  }

  void _startBossArena(LiteEnemyKind boss) {
    final offset = (_rng.nextDouble() - .5) * 1.2;
    obstacles.addAll([
      _bossHallCover(9, 5.5 + offset, 1.6, 2.6, breakable: true),
      _bossHallCover(12.8, 13.6 - offset, 2.2, 2.8, breakable: true),
      _bossHallCover(18.5, 9.35 + offset, 1.3, 3.3, breakable: true),
      _bossHallCover(23, 4.5 - offset, 2.1, 2.4, breakable: true),
      _bossHallCover(24.4, 15.4 + offset, 1.55, 2.4, breakable: true),
    ]);
    final archon = boss == LiteEnemyKind.arconte;
    quests.addAll([
      if (archon)
        LiteQuest('p$stage:breccia', 'Porta l’Arconte alla seconda fase', 1, 12)
      else
        LiteQuest('p$stage:evocazioni', 'Disperdi due echi', 2, 4),
      LiteQuest('p$stage:riparo', 'Abbatti un riparo', 1, 6),
      LiteQuest(
        'p$stage:${boss.name}',
        'Sconfiggi ${boss.label}',
        1,
        archon ? 35 : 20,
        major: true,
      ),
    ]);
    _eliteReleased = true;
    _placeSecretRoom();
    final defender = _spawnEnemy(
      boss,
      _expandedArea ? chamberCenter : _bossHallPoint(const Point(27.8, 11)),
    )..cooldown = .75;
    _seatChampion(defender);
    message = archon
        ? 'L’Arconte delle Fratture si risveglia. Evita i segni a terra.'
        : 'Piano $stage · Veyrth. Elimina i suoi echi per renderlo vulnerabile.';
  }

  LiteEnemyKind _specialKind(int floor) {
    if (floor == lastStage) {
      return _legacyVeyrthFinal ? LiteEnemyKind.veyrth : LiteEnemyKind.arconte;
    }
    if (floor == veyrthStage) return LiteEnemyKind.veyrth;
    if (_usesFloorCycle(floor)) return _floorCycleKind(floor);
    if (solarCampaign) {
      return switch (floor) {
        3 => LiteEnemyKind.guardianoLunare,
        6 => LiteEnemyKind.guardiaLunare,
        9 => LiteEnemyKind.ombra,
        12 => LiteEnemyKind.divoramitu,
        15 => LiteEnemyKind.divoramituBoss,
        18 => LiteEnemyKind.aberrazioneSolare,
        21 => LiteEnemyKind.diavolo,
        _ => LiteEnemyKind.eliteLunare,
      };
    }
    switch (floor) {
      case 3:
        return LiteEnemyKind.luce;
      case 9:
        return LiteEnemyKind.ombra;
      case 15:
        return LiteEnemyKind.divoramituBoss;
      case 18:
        return LiteEnemyKind.eliteSolare;
      case 21:
        return LiteEnemyKind.diavolo;
    }
    if (explorationRoutes && floor == 0) {
      if (_startingBiome == LiteBiome.campo && seed % 7 == 5) {
        return LiteEnemyKind.fayrek;
      }
      return switch (_startingBiome) {
        LiteBiome.postea => LiteEnemyKind.ragnoSaldatore,
        LiteBiome.deserto => LiteEnemyKind.rasvyr,
        LiteBiome.orea => LiteEnemyKind.orbryx,
        _ =>
          _startingBiome == LiteBiome.campo
              ? LiteEnemyKind.granScostumato
              : _startingBiome == LiteBiome.foresta
              ? LiteEnemyKind.forestDemon
              : LiteEnemyKind.costrutto,
      };
    }
    final rotation = LiteBiome.legacy.contains(_startingBiome)
        ? LiteBiome.legacy
        : LiteBiome.values;
    final habitat =
        rotation[(_startingBiome.index + floor ~/ 6) % rotation.length];
    return switch (habitat) {
      LiteBiome.campo => LiteEnemyKind.granScostumato,
      LiteBiome.foresta =>
        _startingBiome == LiteBiome.orea && floor > 0
            ? LiteEnemyKind.nymboryth
            : LiteEnemyKind.forestDemon,
      LiteBiome.dungeon => LiteEnemyKind.costrutto,
      LiteBiome.postea => LiteEnemyKind.miruscyrus,
      LiteBiome.deserto =>
        floor == 0 ? LiteEnemyKind.costrutto : LiteEnemyKind.vegliante,
      LiteBiome.orea =>
        floor == 0 ? LiteEnemyKind.forestDemon : LiteEnemyKind.nymboryth,
    };
  }

  LiteEnemy _spawnEnemy(
    LiteEnemyKind kind,
    Point<double> candidate, {
    double? maxHealth,
    LiteCoopFighter? mirrorOf,
    int? pupParent,
    LiteEnemy? summonedBy,
    bool alternateLivery = true,
    int? originFloor,
    bool applyEnemyBalance = true,
    bool applySeedLife = true,
    bool bossEncounter = false,
    int? replayedBossFloor,
    double? partyLifeMultiplier,
  }) {
    const fallback = Point<double>(27.4, 11);
    final p = _safePoint(
      candidate,
      kind.radius,
      _deepChamber ? _bossHallPoint(fallback) : floorPoint(fallback),
    );
    final upgradedFayrek =
        kind == LiteEnemyKind.fayrek && replayedBossFloor == null;
    final baseLife = upgradedFayrek ? _fayrekUpgradedLife : kind.health;
    final maxHp =
        maxHealth ??
        (kind.echo
            ? baseLife.toDouble()
            : (baseLife *
                          difficulty.enemyStrength *
                          (1 + .10 * stage) *
                          (1 +
                              enemyLifeBonusAt(
                                    stage,
                                    late: !_legacyVeyrthFinal,
                                  ) /
                                  100) *
                          (1 + challengeBonus(stage, kind).life / 100) *
                          (arenaTrial == LiteArenaTrial.muraglia ? 1.25 : 1) *
                          (kind == LiteEnemyKind.aerovyr ? 1.54 : 1) *
                          (partyLifeMultiplier ?? monsterLifeMultiplier))
                      .roundToDouble() +
                  (kind == LiteEnemyKind.luce || kind == LiteEnemyKind.ombra
                      ? _power(LitePowerUp.cuore)
                      : 0));
    final ordinal = _nextId++;
    final hueSeed = _LiteRandom(seed ^ (stage * 7919) ^ (ordinal * 461));
    final hueChance = hueSeed.nextInt(100);
    final palettes = kind.canonicalLiveries;
    final livery =
        alternateLivery &&
            stage >= 4 &&
            maxHp > 1 &&
            !kind.echo &&
            kind != LiteEnemyKind.luce &&
            kind != LiteEnemyKind.ombra &&
            hueChance < (kind.boss ? 9 : 14)
        ? (palettes.isNotEmpty
              ? palettes[hueSeed.nextInt(palettes.length)]
              : hueSeed.nextInt(2) == 0
              ? LiteEnemyLivery.braci
              : LiteEnemyLivery.eclissi)
        : null;
    final fiveFlames =
        kind == LiteEnemyKind.diavolo &&
        realm == LiteRealm.inferno &&
        actRoom == LiteSecondAct.actTwoRooms;
    final profile = LiteEnemyProfile.forKind(
      kind,
      difficulty,
      originFloor:
          originFloor ?? (inThirdAct ? lastStage + 1 + thirdRoom : stage),
      champion: kind.elite || kind.boss,
      applyBalance: explorationRoutes && applyEnemyBalance && maxHealth == null,
    );
    final seedLife =
        applySeedLife &&
            !kind.echo &&
            (kind != LiteEnemyKind.lupoLunare || _wolfHostility)
        ? _seedEnemyScale
        : 1;
    final enemy =
        LiteEnemy(
            ordinal,
            kind,
            p,
            maxHp *
                kind.spawnLifeScale *
                profile.lifeScale *
                (livery?.lifeScale ?? 1) *
                (fiveFlames ? 1.34 : 1) *
                seedLife,
          )
          ..profile = profile
          ..fiveFlames = fiveFlames
          .._upgradedFayrek = upgradedFayrek
          ..pupParent = pupParent
          .._rushReinforcement =
              summonedBy != null &&
              (summonedBy._rushReinforcement || _rushBossFor(summonedBy) != null)
          ..livery = livery;
    if (bossShieldRules && summonedBy == null && (kind.boss || bossEncounter)) {
      // The visible campaign floor includes real Act III and secret floors.
      // Visiting an optional room leaves this floor unchanged.
      final floor = replayedBossFloor ?? visibleCampaignFloor;
      final capacity = (difficulty._bossShieldPerFloor * floor).toDouble();
      enemy
        .._bossShieldCapacity = capacity
        .._bossShield = capacity;
    }
    _setEnemyPerception(enemy);
    if (kind == LiteEnemyKind.ragnoSaldatore) enemy.cooldown = 1.45;
    if (kind == LiteEnemyKind.veyrth) enemy.cooldown = .75;
    if (kind == LiteEnemyKind.luce || kind == LiteEnemyKind.ombra) {
      final source = mirrorOf;
      final item = source?.weapon ?? weapon;
      final kit = source?.supply ?? supply;
      final sourceLevel = source?.level ?? level;
      final damage = source == null
          ? weaponDamage
          : (8 +
                    2 * (sourceLevel - 1) +
                    item.damageBonus +
                    source.permanentDamage) *
                (1 + kit.forgeRank(item) * .04);
      enemy.mirror = LiteMirrorBuild(
        hero: source?.hero ?? hero,
        weapon: item,
        slots: campaignQuickSlots
            ? [
                for (var i = 0; i < LiteScroll.ordinary.length; i++)
                  if (combatScrollAt(i, source) case final scroll?) scroll,
              ]
            : source == null
            ? [...equippedScrolls]
            : kit.scrolls.keys.take(4).toList(),
        quantities: source == null
            ? [...scrolls]
            : [for (final entry in LiteScroll.values) kit.scrolls[entry] ?? 0],
        learned: source == null ? {...learnedScrolls} : {},
        chosenArt: activeArt(source),
        secondaryArt: extraArt(source),
        sourceLevel: sourceLevel,
        forgeRank: kit.forgeRank(item),
        playerId: source?.id ?? 0,
        playerName: source?.name,
        oculum: source?.maxOculum ?? maxOculum,
        damage: damage * (kind == LiteEnemyKind.luce ? 1.12 : 1),
        shield:
            (item == LiteWeapon.spadaScudo ? 6.0 : 0.0) +
            (_power(LitePowerUp.cuore) / 3).ceil(),
        powers: Map.unmodifiable(_powerRanks),
      );
    }
    enemy.cooldown += _rng.nextDouble() * .5;
    enemies.add(enemy);
    if (kind == LiteEnemyKind.divoramitu) {
      for (final side in [-1, 1]) {
        _spawnEnemy(
          LiteEnemyKind.cuccioloDivoramitu,
          p + Point(-1.7, 1.95 * side),
          pupParent: enemy.id,
        );
      }
    }
    return enemy;
  }

  Point<double> get _floorSpawn => inSecretAct
      ? secretFloorArrival
      : usesSeed67Map
      ? LiteFloorExploration._seed67Arrival
      : usesExplorableFloor
      ? floorPoint(LiteFloorExploration._explorationStart)
      : _spawn;

  Point<double> _coopSpawn(int index) =>
      _floorSpawn +
      Point<double>(.85 * (1 + index ~/ 2), index.isEven ? 1 : -1);

  LiteCoopFighter? coopFighter(String account) {
    for (final fighter in coopFighters) {
      if (fighter.account == account) return fighter;
    }
    return null;
  }

  /// The host is first. Guest order is preserved in saves and network frames,
  /// including when a guest disconnects and reconnects.
  int coopPlayerSeat(LiteCoopFighter? guest) =>
      guest == null ? 0 : coopFighters.indexOf(guest) + 1;

  bool addCoopFighter(
    String account,
    String name,
    LiteHero hero,
    LiteWeapon weapon, {
    Map<LitePermanentUpgrade, int> upgrades = const {},
    bool customAttributes = false,
    bool assassinTactical = false,
    bool allowGlue = false,
    bool allowMechanicalChicken = false,
  }) {
    if (coopFighters.length >= playerCount - 1 ||
        coopFighter(account) != null ||
        (!stageClear && (stage != 0 || time > 0))) {
      return false;
    }
    final startingWeapon = hero.startingWeapon(
      weapon,
      assassinTactical: assassinTactical,
    );
    coopFighters.add(
      LiteCoopFighter(
          account,
          name,
          hero,
          _coopSpawn(coopFighters.length),
          _liteBaseLife +
              (upgrades[LitePermanentUpgrade.vita] ?? 0) *
                  LitePermanentUpgrade.vita.points,
          startingWeapon,
          id: _nextId++,
          customAttributes: customAttributes,
          assassinTactical: assassinTactical,
          allowGlue: allowGlue,
          allowMechanicalChicken: allowMechanicalChicken,
          upgrades: Map.unmodifiable(upgrades),
        )
        .._teamBlockBonus = _power(LitePowerUp.ferroVivo).round()
        ..shield =
            _startingShield(hero, startingWeapon) +
            _power(LitePowerUp.pelleRunica) +
            (upgrades[LitePermanentUpgrade.scudo] ?? 0) *
                LitePermanentUpgrade.scudo.points
        ..oculum = 10.0 + (upgrades[LitePermanentUpgrade.oculum] ?? 0),
    );
    return true;
  }

  static double _startingShield(LiteHero hero, LiteWeapon weapon) =>
      weapon.moveset == LiteWeapon.spadaScudo
      ? (hero == LiteHero.cavaliereLunare ? 12 : 6)
      : hero == LiteHero.scostubandito
      ? _banditShield
      : 0;

  void suspendCoopControls() {
    for (final fighter in coopFighters) {
      fighter._inputAge = 2;
      _releaseCoopControls(fighter);
    }
  }

  void _releaseCoopControls(LiteCoopFighter fighter) {
    fighter
      ..movement = const Point(0, 0)
      ..firing = false
      .._attackHeld = false
      .._block.held = false;
    setGhostBodyBlock(false, fighter);
    endRescue(fighter);
  }

  bool setCoopControls(
    String account,
    Point<double> move,
    Point<double> target, {
    required bool attack,
    bool holdAttack = false,
    bool dodge = false,
    bool dash = false,
    bool reload = false,
    bool slow = false,
    bool open = false,
    bool rifleSkill = false,
    bool bomb = false,
    bool block = false,
    bool rescue = false,
    bool rest = false,
    bool weaponArt = false,
    bool assassinBox = false,
  }) {
    final fighter = coopFighter(account);
    final match = _tctMatch;
    final fight = match?.currentFight;
    if (fighter == null ||
        finished ||
        (match != null && (fight == null || !match.canFight(fight, account))) ||
        !move.x.isFinite ||
        !move.y.isFinite ||
        !target.x.isFinite ||
        !target.y.isFinite) {
      return false;
    }
    fighter._inputAge = 0;
    if (briganteTrapMoving(fighter.id)) return true;
    if (move.magnitude > .01 ||
        attack ||
        holdAttack ||
        dodge ||
        dash ||
        reload ||
        open ||
        rifleSkill ||
        bomb ||
        block ||
        rescue ||
        rest ||
        weaponArt ||
        assassinBox) {
      wakeIdleScene(fighter.id);
    }
    if (isGhost(fighter)) {
      final facing = _unit(target - fighter.position);
      if (facing.magnitude > .001) fighter.aim = facing;
      fighter
        ..movement = _inputMotion(move)
        .._attackHeld = holdAttack;
      if (rest && canUseGhostBodyRest(fighter)) {
        useRest(fighter);
      } else if (rest) {
        tapGhostPossession(fighter);
      }
      if (open) _useGhostBodyOpen(target, fighter);
      if (dash) dashGhostBody(target, fighter);
      setGhostBodyBlock(block, fighter);
      if (attack) ghostPunch(target, fighter);
      if (dodge) ghostTalent(target, fighter);
      return true;
    }
    if (fighter.hp <= 0) return false;
    if (fighter._night.stun > 0 || fighter.conditions.frozen) {
      fighter
        ..movement = const Point(0, 0)
        ..firing = false
        .._attackHeld = false
        .._block.held = false;
      endRescue(fighter);
      return false;
    }
    if (gripRemaining(fighter) > 0 ||
        _fayrekFlights.containsKey(fighter.id) ||
        banditRopes(fighter) > 0 ||
        _banditEscape?.launches.containsKey(fighter.id) == true) {
      fighter.movement = const Point(0, 0);
      fighter.firing = false;
      return true;
    }
    final aim = _unit(target - fighter.position);
    if (aim.magnitude > 0) fighter.aim = aim;
    fighter
      ..movement = _inputMotion(move)
      ..firing = attack || fighter.firing
      .._attackHeld = holdAttack
      .._slow = slow;
    final heldBeforeInteract = hasLooseRock(fighter);
    if (rest) useRest(fighter);
    if (rescue) {
      if (fighter._rescue == null) beginRescue(fighter);
    } else {
      endRescue(fighter);
    }
    fighter._block.held = block && fighter._block.brokenFor <= 0;
    if (fighter._rescue != null) {
      fighter._assassinSideBlade = 0;
      fighter._windup = 0;
      fighter.firing = false;
    }
    if (hasLooseRock(fighter)) {
      fighter.firing = false;
      if (attack && heldBeforeInteract) throwLooseRock(target, fighter);
    }
    if (assassinBox) toggleAssassinBox(fighter);
    final talent = dodge && !fighter.blocking && fighter._rescue == null;
    if (open) _useOpen(target, fighter);
    if (weaponArt) useWeaponArt(target, fighter);
    if (rifleSkill) {
      if (fighter.hero == LiteHero.reGoblin) {
        this._raiseByRoyalCall(fighter);
      } else if (fighter.hero == LiteHero.slimeBlu) {
        this._slimeDash(target, fighter);
      } else {
        _armBanditRifle(fighter);
      }
    }
    if (bomb) _throwBanditBomb(target, fighter);
    if (talent) _useCoopTalent(fighter, target);
    if (reload &&
        fighter._rescue == null &&
        !_beginPistolReload(fighter) &&
        hasBow(fighter) &&
        fighter.arrows < bowCapacity &&
        fighter._reload <= 0) {
      fighter._reload = reloadDuration;
    }
    if (dash && fighter._dashCooldown <= 0 && fighter._dashRemaining <= 0) {
      _openAssassinBox(fighter);
      if (_tryPadDash(target, fighter)) {
        _activateAssassinVeil(fighter);
        return true;
      }
      _startCoopDash(
        fighter,
        fighter.movement.magnitude > .01 ? fighter.movement : fighter.aim,
      );
    }
    return true;
  }

  void _startCoopDash(LiteCoopFighter fighter, Point<double> direction) {
    if (fighter._dashCooldown > 0 || fighter._dashRemaining > 0) return;
    fighter
      .._dashRemaining = .19
      .._dashSpeed = 15 * fighter.supply._raysertchDashSpeed
      .._dashDirection = direction
      .._dashCooldown = 1.1;
    _beginBurstTrace(
      fighter._bandit.dodgeReady ? LiteBurstKind.phase : LiteBurstKind.dash,
      fighter._dashRemaining,
      fighter: fighter,
    );
    if (fighter._bandit.dodgeReady) {
      fighter._bandit.dodgeReady = false;
      fighter._protectMovement(fighter._dashRemaining);
    }
    _activateAssassinVeil(fighter);
  }

  void _tickCoop(double elapsed) {
    for (final fighter in coopFighters) {
      _tickAllyConditions(fighter, elapsed);
      if (dead) return;
      _tickCoopFighter(fighter, elapsed);
    }
  }

  void _tickCoopFighter(
    LiteCoopFighter fighter,
    double elapsed, {
    bool trackStride = true,
  }) {
    final wasConnected = fighter.connected;
    fighter._inputAge += elapsed;
    // Keep committed strikes, but never carry a held or queued action across
    // a lost input connection. A new neutral heartbeat must stay neutral.
    if (!fighter.hired && wasConnected && !fighter.connected) {
      _releaseCoopControls(fighter);
    }
    if (!fighter.connected) endRescue(fighter);
    if (fighter.hp <= 0) {
      if (!fighter.connected) {
        setGhostBodyBlock(false, fighter);
      } else if (isGhost(fighter)) {
        final before = fighter.position;
        fighter.position = _moveGhostOrBody(before, fighter.movement, elapsed, fighter);
        fighter.stride._track(before, fighter.position, elapsed);
        if (fighter._attackHeld) {
          ghostPunch(fighter.position + fighter.aim, fighter);
        }
      }
      return;
    }
    this._tickNight(fighter, elapsed);
    fighter._night.solarMace = max(0, fighter._night.solarMace - elapsed);
    fighter._night.solarMantle = max(0, fighter._night.solarMantle - elapsed);
    this._tickSupply(elapsed, fighter: fighter);
    _tickRelicMana(elapsed, fighter);
    if (_fayrekFlights.containsKey(fighter.id)) return;
    final beforeMove = fighter.position;
    final movementTime = _alliedMovementTime(elapsed);
    final boxed = fighter.assassinBoxActive;
    final walking = (fighter._slow || boxed) && fighter._dashRemaining <= 0;
    final groundSpeed =
        this.terrainSpeedAt(fighter.position, enemy: false) *
        _divoramituAllyPace(fighter.position, actorId: fighter.id) *
        _divoramituRivalPace(fighter.position, fighter.id) *
        _tctShockMoveScale(fighter.id) *
        iceMovementScale(fighter) *
        (fighter.supply._briganteOpen > 0 ? LiteBrigante.moveScale : 1);
    final contractPace = fighter.hired
        ? _tctMatch == null
              ? 1 + _power(LitePowerUp.legameVigile)
              : _tctCompanionPace(fighter)
        : 1.0;
    final attackElapsed =
        elapsed *
        _divoramituAllyAttack(fighter.position, actorId: fighter.id) *
        contractPace *
        fighter.conditions._pace;
    fighter.cooldown = max(0, fighter.cooldown - attackElapsed);
    fighter.weaponArtCooldown = max(0, fighter.weaponArtCooldown - elapsed);
    fighter._clashRemaining = max(0, fighter._clashRemaining - elapsed);
    fighter._protection = max(0, fighter._protection - elapsed);
    fighter._movementProtection = max(0, fighter._movementProtection - elapsed);
    fighter._shadowProtection = max(0, fighter._shadowProtection - elapsed);
    fighter._dodgeCooldown = max(0, fighter._dodgeCooldown - elapsed);
    fighter._staffCooldown = max(0, fighter._staffCooldown - elapsed);
    fighter._bombCooldown = max(0, fighter._bombCooldown - elapsed);
    fighter._dashCooldown = max(0, fighter._dashCooldown - elapsed);
    fighter._openCooldown = max(0, fighter._openCooldown - elapsed);
    if (fighter.plagueForm) {
      fighter._plagueFormRemaining = max(
        0,
        fighter._plagueFormRemaining - elapsed,
      );
      if (!fighter.plagueForm) fighter.hp /= 2;
    }
    fighter._bandit.punchCooldown = max(
      0,
      fighter._bandit.punchCooldown - elapsed,
    );
    fighter._springPose = max(0, fighter._springPose - elapsed);
    if (fighter._reload > 0) {
      fighter._reload = max(0, fighter._reload - elapsed);
      if (fighter._reload <= 1e-9) fighter.arrows = bowCapacity;
    }
    if (briganteTrapMoving(fighter.id) || fighter.conditions.frozen) return;
    if (fighter._dashRemaining > 0) {
      final slice = min(movementTime, fighter._dashRemaining);
      fighter.position = _dashLandings.containsKey(fighter.id)
          ? _advancePadDash(
              fighter.position,
              fighter._dashRemaining,
              movementTime,
              fighter.id,
            )
          : _move(
              fighter.position,
              fighter._dashDirection *
                  (fighter._dashSpeed * slice * groundSpeed),
              _playerRadius,
            );
      fighter._dashRemaining = max(0, fighter._dashRemaining - movementTime);
      _recordBurstTrace(fighter.id, fighter.position, fighter._dashRemaining);
    } else if (fighter.connected &&
        fighter._night.stun <= 0 &&
        !_shadowRays.containsKey((false, fighter.id)) &&
        fighter.movement.magnitude > .01) {
      fighter.position = _move(
        fighter.position,
        fighter.movement *
            ((boxed ? 1.65 : (walking ? 3.2 : 6.5)) *
                movementTime *
                (fighter._night.sanguine > 0 ? 2 : 1) *
                fighter.supply._vampireMoveScale *
                _treasureMoveScale(fighter) *
                groundSpeed *
                contractPace *
                fighter.conditions._pace),
        _playerRadius,
      );
    }
    fighter.position = _keepOutsideExpansionArena(
      beforeMove,
      fighter.position,
      fighter,
    );
    if (trackStride) {
      fighter.stride._track(
        beforeMove,
        fighter.position,
        elapsed,
        walking: walking,
      );
    }
    _hitBriganteRush(beforeMove, fighter.position, fighter);
    final item = fighter.weapon;
    if (!fighter.connected ||
        fighter._night.stun > 0 ||
        fighter._night.bat > 0) {
      fighter._assassinSideBlade = 0;
    }
    if (fighter._night.stun > 0 || fighter._night.bat > 0) return;
    if (fighter._assassinSideBlade > 0) {
      fighter._assassinSideBlade = max(
        0,
        fighter._assassinSideBlade - attackElapsed,
      );
      if (fighter._assassinSideBlade <= 1e-9) {
        fighter._assassinSideBlade = 0;
        if (fighter.hero == LiteHero.assassino &&
            item == LiteWeapon.doppieLame &&
            fighter._rescue == null) {
          _assassinBlade(
            fighter.position,
            fighter._strike,
            fighter,
            followThrough: true,
          );
        }
      }
    }
    if (_hasStaff(fighter) &&
        fighter.connected &&
        fighter._staffCooldown == 0 &&
        _staffShock(
          fighter.position,
          4.0 + (fighter.level - 1) ~/ 3,
          sourceFighterId: fighter.id,
        )) {
      fighter._staffCooldown = staffShockInterval;
    }
    if (fighter._chakramRecovery > 0 && !_activeChakrams(fighter)) {
      fighter._chakramRecovery = max(
        0,
        fighter._chakramRecovery - elapsed / arenaSpeed,
      );
    }
    if (fighter._attackHeld && fighter.connected) {
      fighter._heldRecovery = _heldAttackDelay(elapsed, fighter);
    }
    if (fighter._windup > 0) {
      fighter._windup = max(0, fighter._windup - attackElapsed);
      if (fighter._windup <= 1e-9) {
        fighter._windup = 0;
        _coopStrike(fighter, fighter._strike);
      }
    } else if (fighter.firing ||
        fighter._attackHeld && fighter._heldRecovery <= 0) {
      _beginCoopStrike(fighter);
    }
  }

  void _useCoopTalent(LiteCoopFighter fighter, [Point<double>? target]) {
    if (fighter._rescue != null || fighter.blocking || fighter.clashDashing) {
      return;
    }
    if (fighter.hero == LiteHero.ashley &&
        fighter._dodgeCooldown <= 0 &&
        fighter._windup <= 0) {
      fighter
        .._dodgeCooldown = springCooldown
        .._springPose = .28;
      _melee(
        fighter.position,
        fighter.aim,
        LiteWeapon.guanti,
        14.0 + 2 * (fighter.level - 1),
        ownerCanHeal: false,
        sourceCloneId: fighter.id,
        reach: springRange,
        minDot: .86,
      );
    }
    if (fighter.hero == LiteHero.duplicatore) {
      final cost = _duplicate(
        fighter.position,
        fighter.aim,
        fighter.weapon,
        fighter.hp,
        fighter.maxHp,
        ownerId: fighter.id,
      );
      fighter.hp -= cost;
    }
    if (fighter.hero == LiteHero.scostubandito && fighter._windup <= 0) {
      _banditPunch(
        fighter.position,
        fighter.aim,
        fighter._bandit,
        fighter.level,
        fighter.id,
      );
    }
    if ((fighter.hero.specialTalent &&
            fighter.hero != LiteHero.scostubandito) ||
        LiteErrato.forHero(fighter.hero) != null) {
      _npcTalent(
        fighter.aim,
        fighter,
        target: target ?? fighter.position + fighter.aim * 5,
      );
    }
    if (fighter.hero == LiteHero.evasore &&
        fighter._dodgeCooldown <= 0 &&
        fighter._dashRemaining <= 0) {
      final direction = fighter.movement.magnitude > .01
          ? fighter.movement
          : fighter.aim;
      fighter
        .._dashRemaining = .21
        .._dashSpeed = 15
        .._dashDirection = direction
        .._dodgeCooldown = 3.2
        .._protectMovement(.21);
      _beginBurstTrace(LiteBurstKind.phase, .21, fighter: fighter);
    }
  }

  bool _beginCoopStrike(LiteCoopFighter fighter) {
    final item = fighter.weapon;
    if (hasLooseRock(fighter) ||
        !fighter.connected ||
        fighter.hp <= 0 ||
        fighter._night.stun > 0 ||
        fighter._night.bat > 0 ||
        fighter._rescue != null ||
        fighter.clashDashing ||
        fighter.cooldown > 0 ||
        fighter._windup > 0 ||
        item == LiteWeapon.pistolaRicognitore && !_pistolReady(fighter) ||
        item.moveset == LiteWeapon.chakram && !_chakramReady(fighter) ||
        item.moveset == LiteWeapon.arco &&
            fighter._night.solarMace <= 0 &&
            (fighter.arrows <= 0 || fighter._reload > 0)) {
      return false;
    }
    fighter.firing = false;
    if (fighter.blocking) fighter._block.exposedFor = 1;
    _openAssassinBox(fighter);
    final speed = attributeAttackSpeed(fighter);
    fighter.cooldown =
        _weaponRecovery(item, fighter.openCooldown, fighter.openGrade) / speed;
    if (item == LiteWeapon.pistolaRicognitore) {
      fighter.cooldown = _pistolRecovery(fighter) / speed;
    }
    if (item.moveset == LiteWeapon.arco && fighter._night.solarMace <= 0)
      fighter.arrows--;
    fighter._strike = fighter.aim;
    fighter._windup =
        fighter.hero == LiteHero.doppelganger ||
            fighter.hero.bodyOnly ||
            fighter._night.solarMace > 0
        ? 0
        : item.chargeSeconds / speed;
    if (fighter.hero == LiteHero.doppelganger) {
      fighter.cooldown = (fighter._mimic == null ? .64 : .82) / speed;
    }
    if (fighter._windup == 0) _coopStrike(fighter, fighter._strike);
    return true;
  }

  void _coopStrike(LiteCoopFighter fighter, Point<double> direction) {
    if (fighter.blocking && !fighter.blockExposed) {
      fighter._block.exposedFor = 1;
    }
    fighter._weaponReleasedAt = time;
    _withLusierVolley(fighter.position, direction, fighter, () {
      final firstShot = projectiles.length;
      _coopMainStrike(fighter, direction);
      if (!fighter.clashDashing) {
        _castFusedAttack(fighter.position, direction, fighter, firstShot);
      }
    });
    _swingClownHammer(fighter.position, direction, fighter);
  }

  void _coopMainStrike(LiteCoopFighter fighter, Point<double> direction) {
    if (fighter.hero == LiteHero.assassino &&
        fighter.weapon == LiteWeapon.doppieLame) {
      _assassinBlade(
        fighter.position,
        direction,
        fighter,
        followThrough: false,
      );
      if (fighter.clashDashing) return;
      fighter._assassinSideBlade =
          _assassinFollowThrough / attributeAttackSpeed(fighter);
      if (fighter._dashRemaining <= 0) {
        final reposition = fighter.movement.magnitude > .01
            ? fighter.movement
            : direction;
        _beginTravel(reposition, 1.05, fighter._assassinSideBlade, fighter);
      }
      return;
    }
    if (fighter.hero.bodyOnly) {
      _bodyStrike(
        fighter.hero,
        fighter.position,
        direction,
        fighter.level,
        fighter,
      );
      fighter.cooldown =
          fighter.hero.bodyAttackRecovery / attributeAttackSpeed(fighter);
      return;
    }
    if (fighter.hero == LiteHero.guardianoSolare &&
        fighter._night.solarMace > 0) {
      _melee(
        fighter.position,
        direction,
        LiteWeapon.guanti,
        23 + fighter.level * 1.9 + _attributeDamage(fighter),
        reach: 2.65 * attributeAttackReach(fighter),
        minDot: .22,
        ownerCanHeal: false,
        sourceCloneId: fighter.id,
      );
      return;
    }
    if (_animalStrike(
      fighter.hero,
      fighter.position,
      direction,
      fighter.level,
      fighter.id,
    ))
      return;
    if (fighter.hero == LiteHero.slimeBlu &&
        fighter.weapon.moveset == LiteWeapon.guanti) {
      _melee(
        fighter.position,
        direction,
        LiteWeapon.guanti,
        9 + fighter.level.toDouble() + _attributeDamage(fighter),
        reach: 2.15 * attributeAttackReach(fighter),
        minDot: .1,
        ownerCanHeal: false,
        sourceCloneId: fighter.id,
      );
      return;
    }
    if (fighter.hero == LiteHero.doppelganger) {
      _mimicStrike(fighter._mimic, fighter.position, direction, fighter.id);
      return;
    }
    _weaponAction(
      fighter.position,
      direction,
      fighter.weapon,
      _guestWeaponDamage(fighter, fighter.weapon),
      ownerCanHeal: false,
      sourceCloneId: fighter.id,
    );
  }

  Point<double> _enemyAimFrom(
    Point<double> from, {
    bool ignoreBreakable = false,
    LiteFloorPlatform? targetArea,
    void Function(int)? onVisibleRecipient,
  }) {
    bool inside(Point<double> at) => targetArea?.contains(at) ?? true;
    final concealment = concealmentBushes.isNotEmpty;
    final veiled = _assassinVeiled;
    final boxes =
        assassinBoxActive ||
        coopFighters.any((fighter) => fighter.assassinBoxActive);
    final hostVisible =
        !hostDown &&
        _night.bat <= 0 &&
        !veiled &&
        !idleAssassinInvisible(0) &&
        !stillnessRingInvisible(0);
    if (hostVisible &&
        !concealment &&
        !boxes &&
        clones.isEmpty &&
        coopFighters.isEmpty) {
      if (!inside(position)) return from;
      onVisibleRecipient?.call(0);
      return position;
    }
    final observer = concealment || veiled || boxes
        ? enemies
              .where((enemy) => enemy.position == from && enemy.hp > 0)
              .firstOrNull
        : null;
    final mind = observer == null ? null : _aggressiveSight[observer.id];
    if (veiled) {
      final lastKnown =
          observer?.guard?.lastSeen ??
          mind?.lastSeen ??
          observer?.attackTarget ??
          from;
      return inside(lastKnown) ? lastKnown : from;
    }
    Point<double>? visible;
    int? visibleRecipient;
    var visibleDistance = double.infinity;
    final lastSeen = mind?.lastSeen;
    var nearest = (concealment || boxes) && lastSeen != null && inside(lastSeen)
        ? lastSeen
        : from;
    var nearestDistance = double.infinity;
    void consider(Point<double> candidate, int id) {
      if (!inside(candidate) ||
          idleAssassinInvisible(id) ||
          stillnessRingInvisible(id)) {
        return;
      }
      final box = boxes ? _boxForHuman(id) : null;
      if (box != null && !box.witnesses.contains(observer?.id)) return;
      if (inExplorationAtrium(candidate) ||
          concealment &&
              bushBlocksSight(
                from,
                candidate,
                ignoreBush: mind?._bushEntries[id],
              )) {
        return;
      }
      final distance = _distanceSquared(from, candidate);
      if (!concealment && box == null && distance < nearestDistance) {
        nearestDistance = distance;
        nearest = candidate;
      }
      if (distance < visibleDistance &&
          !_lineBlocked(from, candidate, ignoreBreakable: ignoreBreakable)) {
        visibleDistance = distance;
        visible = candidate;
        visibleRecipient = id;
      }
    }

    if (hostVisible) {
      consider(position, 0);
    } else if (_controlledGhostBody(0) case final body?) {
      if (body.position != from) consider(body.position, 0);
    }
    void considerAlly(LiteClone ally) {
      if (ally.hp <= 0 || ally.corrupted || companionConcealed(ally)) return;
      if (ally is LiteCoopFighter && ally.night.bat > 0) return;
      consider(ally.position, ally.id);
    }

    for (final fighter in coopFighters) {
      if (!fighter.connected) continue;
      if (_controlledGhostBody(fighter.id) case final body?) {
        if (body.position != from) consider(body.position, fighter.id);
      } else {
        considerAlly(fighter);
      }
    }
    // In a party, visible players take precedence over companions. Legacy
    // solo rooms keep their nearest-target behavior for living duplicates.
    if (visible == null || !_hasRoutedFloor && coopFighters.isEmpty) {
      for (final clone in clones) {
        considerAlly(clone);
      }
    }
    if (visibleRecipient case final id?) onVisibleRecipient?.call(id);
    return visible ?? nearest;
  }

  Iterable<LiteClone> get _damageableAllies => coopFighters.isEmpty
      ? clones
      : [...clones, ...coopFighters.where((p) => p.connected)];

  // Preserve partial joystick pressure while normalizing a keyboard diagonal.
  static Point<double> _inputMotion(Point<double> direction) =>
      direction.magnitude > 1 ? _unit(direction) : direction;

  static Point<double> _unit(Point<double> direction) {
    final length = sqrt(_square(direction.x) + _square(direction.y));
    return length <= 1e-9
        ? const Point(0, 0)
        : Point(direction.x / length, direction.y / length);
  }

  static double _distance(Point<double> a, Point<double> b) =>
      sqrt(_distanceSquared(a, b));

  static double _distanceSquared(Point<double> a, Point<double> b) =>
      _square(b.x - a.x) + _square(b.y - a.y);

  bool _blocked(Point<double> p, double r) => _blockedAt(p.x, p.y, r);

  bool _blockedAt(
    double x,
    double y,
    double radius, {
    bool ignoreBreakable = false,
    bool ignoreAmphorae = false,
    bool overGaps = false,
    LiteObstacle? ignoredWall,
  }) {
    if (x - radius < 0 ||
        y - radius < 0 ||
        x + radius > width ||
        y + radius > height ||
        !overGaps && usesSuspendedFloor && !_supportedBySuspendedFloor(x, y, radius)) {
      return true;
    }
    final radiusSquared = radius * radius;
    for (final wall in obstacles) {
      if (identical(wall, ignoredWall) ||
          overGaps && wall.dashGap ||
          ignoreBreakable && wall.breakable ||
          ignoreAmphorae && wall.amphoraObser != null) {
        continue;
      }
      if (wall._intersects(x, y, radiusSquared)) return true;
    }
    return secretMaze?._blocksPoint(x, y, radius, ignoredWall) ?? false;
  }

  Point<double> _safePoint(Point<double> p, double r, Point<double> fallback) {
    if (!_blocked(p, r)) return p;
    for (final delta in const [
      Point<double>(0, 1.6),
      Point<double>(0, -1.6),
      Point<double>(2, 0),
      Point<double>(-2, 0),
    ]) {
      final next = p + delta;
      if (!_blocked(next, r)) return next;
    }
    return fallback;
  }

  Point<double> _move(Point<double> p, Point<double> offset, double r) {
    final maze = secretMaze;
    final x = p.x + offset.x;
    final nextX = x == p.x ||
            !_blockedAt(x, p.y, r, ignoreAmphorae: true) &&
                !(maze?._blocksAxis(p.x, p.y, x, p.y, r) ?? false)
        ? x
        : p.x;
    final y = p.y + offset.y;
    final nextY = y == p.y ||
            !_blockedAt(nextX, y, r, ignoreAmphorae: true) &&
                !(maze?._blocksAxis(nextX, p.y, nextX, y, r) ?? false)
        ? y
        : p.y;
    return nextX == p.x && nextY == p.y ? p : Point(nextX, nextY);
  }

  void lookAt(Point<double> target) {
    if (clashDashing) return;
    final direction = _unit(target - position);
    if (direction != const Point<double>(0, 0)) aim = direction;
  }

  final _openScenes = <LiteOpenScene>[];
  final _idleFor = <int, double>{};
  final _iceChill = <int, double>{};
  static const idleSceneDelay = 6.0;
  final _shadowRays = <(bool, int), LiteShadowRay>{};
  Iterable<LiteShadowRay> get shadowRays => _shadowRays.values;
  bool _presentingFrame = false;
  LiteOpenScene? get openScene => _openScenes.firstOrNull;
  bool get soloOpenFrozen => _openScenes.isNotEmpty && playerCount == 1;
  bool _autoResumeOpen(LiteOpenScene scene) =>
      scene.hostile || _contractFighterById(scene.actorId) != null;
  bool get soloOpenCanResume => soloOpenFrozen && !_autoResumeOpen(openScene!);
  double _alliedMovementTime(double elapsed) =>
      playerCount > 1 && _openScenes.isNotEmpty
      ? elapsed *
            (LiteOpenScene.coopAllyMovementScale / LiteOpenScene.coopTimeScale)
      : elapsed;

  double get openTimeScale => _openScenes.isEmpty
      ? 1
      : playerCount == 1
      ? 0
      : LiteOpenScene.coopTimeScale;

  LiteOpenScene? openSceneFor(int actorId) =>
      _openScenes
          .where((scene) => !scene.hostile && scene.actorId == actorId)
          .firstOrNull ??
      openScene;

  bool openProtects(int actorId) =>
      _openScenes.any((scene) => !scene.hostile && scene.actorId == actorId);

  /// Advances the presentation clock independently of combat speed.
  void advanceFrame(
    double seconds, {
    Point<double> move = const Point(0, 0),
    bool walk = false,
  }) {
    if (!seconds.isFinite || seconds <= 0) return;
    if (soloOpenCanResume &&
        move.x.isFinite &&
        move.y.isFinite &&
        move.magnitude > .01) {
      _openScenes.clear();
    }
    _presentingFrame = true;
    try {
      var timeToAdvance = seconds;
      while (_openScenes.isNotEmpty && timeToAdvance > 1e-9) {
        _openScenes.removeWhere(
          (scene) =>
              scene.remaining <= 1e-9 &&
              (playerCount > 1 || _autoResumeOpen(scene)),
        );
        if (_openScenes.isEmpty) break;
        if (soloOpenCanResume && openScene!.remaining <= 1e-9) return;
        // A solo final pose can be retained behind another cinematic in a
        // restored frame. Only scenes that are still playing drive the clock.
        final playing = _openScenes
            .where((scene) => scene.remaining > 1e-9)
            .toList(growable: false);
        final beat = min(
          timeToAdvance,
          playing.map((scene) => scene.remaining).reduce(min),
        );
        final scale = openTimeScale;
        if (scale > 0) {
          _advanceSimulation(
            beat * arenaSpeed * scale,
            move: move,
            walk: walk,
            spottingSeconds: beat,
          );
        }
        for (final scene in playing) {
          scene._remaining = max(0, scene.remaining - beat);
        }
        _openScenes.removeWhere(
          (scene) =>
              scene.remaining <= 1e-9 &&
              (playerCount > 1 || _autoResumeOpen(scene)),
        );
        timeToAdvance -= beat;
      }
      _advanceSimulation(
        timeToAdvance * arenaSpeed,
        move: move,
        walk: walk,
        spottingSeconds: timeToAdvance,
      );
    } finally {
      _presentingFrame = false;
    }
  }

  /// Advances simulation time directly without playing a presentation.
  void step(
    double seconds, {
    Point<double> move = const Point(0, 0),
    bool walk = false,
  }) {
    if (seconds.isFinite && seconds > 0) _openScenes.clear();
    _advanceSimulation(seconds, move: move, walk: walk);
  }

  void _advanceSimulation(
    double seconds, {
    required Point<double> move,
    required bool walk,
    double? spottingSeconds,
  }) {
    if (finished ||
        shopOpen ||
        !seconds.isFinite ||
        seconds <= 0 ||
        !move.x.isFinite ||
        !move.y.isFinite) {
      return;
    }
    _registerOpenRoom();
    // Split a long frame so projectiles and charges cannot cross obstacles.
    final total = min(.25, seconds);
    final slices = max(1, (total / (1 / 120)).ceil());
    final elapsed = total / slices;
    final spottingElapsed = elapsed * (spottingSeconds ?? seconds) / seconds;
    final movement = _inputMotion(move);
    final sceneCount = _openScenes.length;
    for (var i = 0; i < slices && !finished; i++) {
      _tick(elapsed, movement, walk, spottingElapsed);
      if (_openScenes.length > sceneCount) break;
    }
  }

  void _tick(
    double elapsed,
    Point<double> movement,
    bool walk,
    double spottingElapsed,
  ) {
    if (inBanditEscape) {
      if (banditEscapeRoom == 0) {
        _freeBanditPartyIfReady();
        return;
      }
      _tickBanditLaunch(elapsed);
      _tickBanditReinforcements(spottingElapsed);
      if (_banditEscape!.launches.containsKey(0)) {
        _burstTime = _clashRemaining = 0;
        movement = const Point(0, 0);
      }
    }
    _tickFayrekFlights(elapsed);
    if (gripRemaining() > 0 || _fayrekFlights.containsKey(0)) {
      movement = const Point(0, 0);
    }
    final boxed = assassinBoxActive;
    _walking = (walk || boxed) && _burstTime <= 0;
    time += elapsed;
    _tickHostConditions(elapsed);
    if (dead) return;
    _tickPocketWatch(spottingElapsed);
    _block.tick(elapsed, exposureElapsed: spottingElapsed);
    for (final fighter in coopFighters) {
      fighter._block.tick(elapsed, exposureElapsed: spottingElapsed);
    }
    _tickGhostTimers(spottingElapsed);
    _gripTick(elapsed);
    void tickArts(LiteRestLoadout kit) {
      kit.artCooldown = max(0, kit.artCooldown - elapsed);
      kit.extraArtCooldown = max(0, kit.extraArtCooldown - elapsed);
    }

    tickArts(supply);
    if (hero == LiteHero.lusierTre) _rechargeLusier(supply, elapsed);
    for (final fighter in coopFighters) {
      tickArts(fighter.supply);
      if (fighter.hero == LiteHero.lusierTre)
        _rechargeLusier(fighter.supply, elapsed);
    }
    if (_burstTraces.isNotEmpty) {
      _burstTraces.removeWhere(
        (_, trace) => time >= trace.fadeStart + LiteBurstTrace.fadeDuration,
      );
    }
    if (groundShots.isNotEmpty) {
      for (final floor in groundShots) {
        floor.remaining -= elapsed;
      }
      groundShots.removeWhere((floor) => floor.remaining <= 0);
    }
    if (_combatImpacts.isNotEmpty &&
        _combatImpacts.first.time <= time - combatImpactDuration) {
      _combatImpacts.removeWhere(
        (impact) => impact.time <= time - combatImpactDuration,
      );
    }
    _tickTctCompanionConditions(elapsed);
    _lastMove = movement;
    _invulnerability = max(0, _invulnerability - elapsed);
    _hitProtectionRemaining = max(0, _hitProtectionRemaining - elapsed);
    _clashRemaining = max(0, _clashRemaining - elapsed);
    final recovery = _power(LitePowerUp.condotto);
    if (recovery > 0) oculum = min(maxOculum, oculum + elapsed * recovery);
    final attackElapsed =
        elapsed *
        _divoramituAllyAttack(position, actorId: 0) *
        conditions._pace;
    _attackCooldown = max(0, _attackCooldown - attackElapsed);
    _scrollCooldown = max(0, _scrollCooldown - elapsed);
    _dashCooldown = max(0, _dashCooldown - elapsed);
    _openCooldown = max(0, _openCooldown - elapsed);
    if (plagueForm) {
      _plagueFormRemaining = max(0, _plagueFormRemaining - elapsed);
      if (!plagueForm) hp /= 2;
    }
    _bandit.punchCooldown = max(0, _bandit.punchCooldown - elapsed);
    _springCooldown = max(0, _springCooldown - elapsed);
    _staffCooldown = max(0, _staffCooldown - elapsed);
    _bombCooldown = max(0, _bombCooldown - elapsed);
    _springPose = max(0, _springPose - elapsed);
    if (_reloadRemaining > 0) {
      _reloadRemaining = max(0, _reloadRemaining - elapsed);
      if (_reloadRemaining <= 1e-9) {
        _reloadRemaining = 0;
        _arrows = bowCapacity;
        if (hasBow() && !rescuing) {
          message = 'Arco ricaricato.';
        }
      }
    }
    if (dodgeCharges < maxDodgeCharges) {
      _dodgeRecharge -= elapsed;
      if (_dodgeRecharge <= 0) {
        dodgeCharges++;
        _dodgeRecharge = max(1.75, 3.2 - dodgeLevel * .36);
      }
    }
    if (!hostDown) {
      this._tickNight(null, elapsed);
      _night.solarMace = max(0, _night.solarMace - elapsed);
      _night.solarMantle = max(0, _night.solarMantle - elapsed);
      this._tickSupply(elapsed);
      weaponArtCooldown = max(0, weaponArtCooldown - elapsed);
      _tickRelicMana(elapsed);
    }
    final beforeMove = position;
    final movementTime = _alliedMovementTime(elapsed);
    final groundSpeed =
        this.terrainSpeedAt(position, enemy: false) *
        _divoramituAllyPace(position, actorId: 0) *
        _divoramituRivalPace(position, 0) *
        _tctShockMoveScale(0) *
        iceMovementScale() *
        (supply._briganteOpen > 0 ? LiteBrigante.moveScale : 1);
    final trapMoving = briganteTrapMoving(0);
    if (!trapMoving &&
        !hostDown &&
        !conditions.frozen &&
        _night.stun <= 0 &&
        _burstTime > 0) {
      position = _dashLandings.containsKey(0)
          ? _advancePadDash(position, _burstTime, movementTime, 0)
          : _move(
              position,
              _burstDirection *
                  (_burstSpeed * min(movementTime, _burstTime) * groundSpeed),
              _playerRadius,
            );
      _burstTime = max(0, _burstTime - movementTime);
      _recordBurstTrace(0, position, _burstTime);
    } else if (isGhost()) {
      position = _moveGhostOrBody(position, movement, elapsed);
    } else if (!trapMoving &&
        !hostDown &&
        _night.stun <= 0 &&
        !_shadowRays.containsKey((false, 0)) &&
        (movement.x != 0 || movement.y != 0)) {
      position = _move(
        position,
        movement *
            ((boxed ? 1.65 : (_walking ? 3.2 : 6.5)) *
                movementTime *
                (1 + _power(LitePowerUp.passo)) *
                (_night.sanguine > 0 ? 2 : 1) *
                supply._vampireMoveScale *
                _treasureMoveScale() *
                groundSpeed *
                conditions._pace),
        _playerRadius,
      );
    }
    position = _keepOutsideExpansionArena(beforeMove, position);
    if (!trapMoving)
      stride._track(beforeMove, position, elapsed, walking: _walking);
    _hitBriganteRush(beforeMove, position, null);
    if (_windup > 0) {
      _windup = max(0, _windup - attackElapsed);
      if (_windup <= 1e-9) {
        _windup = 0;
        if (blocking && !blockExposed) _block.exposedFor = 1;
        if (weapon.moveset == LiteWeapon.doppieLame) {
          _secondBladeReleasedAt = time;
          if (hero == LiteHero.assassino && weapon == LiteWeapon.doppieLame) {
            _assassinBlade(
              position,
              _strikeDirection,
              null,
              followThrough: true,
            );
          } else {
            _melee(
              position,
              _strikeDirection,
              weapon,
              _damageFor(weapon) * .56,
            );
          }
        } else {
          _weaponReleasedAt = time;
          _releaseWeaponWithFusion(position, _strikeDirection);
        }
      }
    }
    if (_chakramRecovery > 0 && !_activeChakrams()) {
      _chakramRecovery = max(0, _chakramRecovery - elapsed / arenaSpeed);
    }
    if (_attackHeld) {
      _heldRecovery = _heldAttackDelay(elapsed);
      if (_heldRecovery <= 0 && !hasLooseRock()) attack(position + aim);
    }
    if (coopFighters.isNotEmpty) _tickCoop(elapsed);
    if (dead) return;
    _tickClownHammers();
    _tickBriganteTrapRescues(elapsed);
    _tickFloorTreasures();
    if (dead) return;
    _tickIdleScenes(spottingElapsed, movement);
    _tickIceChill(spottingElapsed);
    _finishMissingDaggerFeints();
    _tickBriganteDagger(elapsed);
    for (final fighter in coopFighters) {
      _tickBriganteDagger(elapsed, fighter);
    }
    if (_shadowRays.isNotEmpty) _tickShadowRays(elapsed);
    _discoverFloorMap();
    _tickFieldEvent(spottingElapsed);
    _tickCloudWeather(spottingElapsed);
    if (dead) return;
    _tickFloorWingEncounters();
    _tickThirdSideGuard();
    _tickAnnexArena();
    _spawnPosteaScientist();
    if (!pocketWatchActive) _maybeSpawnCoopImpostor();
    if (!hostDown &&
        _hasStaff() &&
        _staffCooldown == 0 &&
        _staffShock(position, 4.0 + (level - 1) ~/ 3)) {
      _staffCooldown = staffShockInterval;
    }
    if (!pocketWatchActive) _tickFinalBeam(elapsed);
    if (dead) return;
    _syncLunarWolves();
    _syncInfernalPact();
    _dismissOwnerlessDemons();
    _recoverStrandedVeyrthEchoes();
    // New summons enter combat on the next substep.
    _tickDivoramituFields(elapsed / arenaSpeed);
    final enemiesAtStart = enemies.length;
    if (!pocketWatchActive) _tickCarriedGhostBodies(elapsed);
    _trackChamberApproach();
    final sheltered = _combatantsSheltered;
    _tickAssassinVeil(spottingElapsed);
    if (!pocketWatchActive) _sampleRoomSight(spottingElapsed, sheltered);
    if (sheltered || usesSuspendedFloor && !hasMapped(LiteMapSector.uscita)) {
      _trialStart += elapsed;
    }
    for (var i = 0; i < enemiesAtStart; i++) {
      final enemy = enemies[i];
      if (enemy.hp > 0 && !pocketWatchActive) {
        _tickEnemyConditions(enemy, elapsed);
        if (enemy.hp <= 0) continue;
        final beforeMove = enemy.position;
        enemy._strikePose = max(0, enemy._strikePose - elapsed);
        if (enemy._fayrekReleasedAttack != null && enemy._strikePose <= 0) {
          enemy._fayrekReleasedAttack = null;
        }
        final hadPoseCue = enemy._hasPoseCue;
        final wasStriking = enemy.strikePose > 0;
        enemy.shockRemaining = max(0, enemy.shockRemaining - elapsed);
        if (isGhostPossessedBody(enemy)) {
          enemy.stunned = max(0, enemy.stunned - elapsed);
          enemy.hitFlash = max(0, enemy.hitFlash - elapsed);
          continue;
        }
        if (enemy.mirror case final mirror? when mirror.shadowVeilRemaining > 0) {
          final veilElapsed =
              elapsed *
              enemy.frozenTearPace(time) *
              _divoramituFieldPace(enemy.position) *
              enemy.conditions._pace;
          mirror.shadowVeilRemaining = max(
            0.0,
            mirror.shadowVeilRemaining - veilElapsed,
          );
        }
        if (_tickEnemyGuard(enemy, elapsed)) {
          enemy.hitFlash = max(0, enemy.hitFlash - elapsed);
          if (enemy.kind == LiteEnemyKind.veyrth) _tickVeyrthSummons(enemy, elapsed);
          enemy.stride._track(beforeMove, beforeMove, elapsed);
          enemy._trackPoseFacing(hadCue: hadPoseCue, wasStriking: wasStriking);
          continue;
        }
        if (enemy.conditions.frozen) continue;
        final attacking = enemy.attacking;
        final tearElapsed = elapsed * enemy.frozenTearPace(time);
        final coldElapsed = tearElapsed * enemy.conditions._coldPace;
        if (enemy.crossingOnPatrol) {
          _tickPatrolFlight(enemy, coldElapsed);
        } else if (sheltered &&
            enemy._patalpa == null &&
            !_cloudGuardSkipsMainShelter(enemy)) {
          _tickIdleSuspendedPatrol(enemy, coldElapsed);
        } else if (!_waitingAtChamberDoor(enemy) &&
            !_enemySwingsAtBriganteDagger(enemy, coldElapsed)) {
          if (enemy._patalpa == null || !_tickPatalpa(enemy, coldElapsed)) {
            _tickResonantEnemy(
              enemy,
              tearElapsed *
                  _divoramituFieldPace(enemy.position) *
                  enemy.conditions._pace,
              reactionSeconds: spottingElapsed,
            );
          } else {
            enemy.hitFlash = max(0.0, enemy.hitFlash - elapsed);
          }
          _resolveEnemyFloorTrap(enemy, beforeMove);
          if (inExplorationAtrium(enemy.position)) {
            enemy.position = beforeMove;
          }
        }
        enemy.stride._track(beforeMove, enemy.position, elapsed);
        if (enemy._hasBossFacing &&
            !attacking &&
            !enemy.attacking &&
            enemy.strikePose <= 0) {
          // Collision avoidance can make a boss walk sideways to its target.
          enemy._bossFacing = enemy.stride.movingFacing ?? enemy._bossFacing;
        }
        enemy._trackPoseFacing(hadCue: hadPoseCue, wasStriking: wasStriking);
        if (attacking && !enemy.attacking && enemy.blocking) {
          enemy._activeGuard.exposedFor = 1;
        }
        if (enemy.kind == LiteEnemyKind.bunnys ||
            enemy._patalpa != null ||
            isPosteaGuard(enemy) ||
            enemy.kind.canonicalId != null) {
          final travel = enemy.position.x - beforeMove.x;
          if (travel.abs() > .002) enemy._bodyFacingRight = travel > 0;
        }
      }
      if (dead || (soloOpenFrozen && _presentingFrame)) return;
    }
    if (_finishBanditCapture()) return;
    _tickSecretTerrain();
    if (!pocketWatchActive) _tickAlertCalls(spottingElapsed, sheltered);
    _tickFauna(elapsed);
    _tickMotherNature(spottingElapsed);
    _tickEmber(elapsed);
    _tickBriganteOpen(elapsed);
    _tickBriganteSword();
    _tickBriganteGuardWaves(elapsed);
    for (final fighter in coopFighters) {
      _tickEmber(elapsed, fighter);
      _tickBriganteOpen(elapsed, fighter);
      _tickBriganteSword(fighter);
    }
    if (dead) return;
    final departingContracts = {
      for (final actor in clones.whereType<LiteCoopFighter>())
        if (actor.hired && _contractExpired(actor)) actor.id,
    };
    if (departingContracts.isNotEmpty) {
      clones.removeWhere(
        (actor) =>
            departingContracts.contains(actor.id) ||
            departingContracts.contains(actor.ownerId),
      );
    }
    final alliesAtStart = clones.length;
    for (var i = 0; i < alliesAtStart; i++) {
      final clone = clones[i];
      final owner = _escortOwnerById(clone.ownerId);
      if (clone is! LiteCoopFighter) clone._growWith(owner?.level ?? level);
      if (clone._rarePetBond != null && (clone.ownerId == 0 || owner != null)) {
        _refreshRarePet(clone, owner);
      }
      clone._forgedWard = max(0, clone._forgedWard - elapsed / arenaSpeed);
      if (clone.expiresAfter case final remaining?) {
        clone.expiresAfter = max(0, remaining - elapsed);
        if (clone.expiresAfter == 0) clone.hp = 0;
      }
      _tickAllyConditions(clone, elapsed);
      if (clone is LiteCoopFighter && clone.hired) clone._block.tick(elapsed);
      if (clone.hp > 0 && _tickCompanionGuard(clone, elapsed)) {
        clone._swing = max(0, clone._swing - elapsed);
        clone.stride._track(clone.position, clone.position, elapsed);
        continue;
      }
      if (briganteTrapMoving(clone.id) ||
          _fayrekFlights.containsKey(clone.id) ||
          clone.conditions.frozen) {
        continue;
      }
      if (clone.hp > 0) {
        final beforeMove = clone.position;
        final preparing = clone.preparingPose > 0;
        clone._swing = max(0, clone._swing - elapsed);
        clone._petDashCooldown = max(
          0,
          clone._petDashCooldown - elapsed / arenaSpeed,
        );
        if (_tctCompanions.containsKey(clone.id) ||
            _tctGuardReceipt(clone) != null) {
          _tickTctCompanion(clone, elapsed);
        } else if (clone.corrupted) {
          _stopPetDash(clone);
          clone._escortLanding = null;
          clone._burrowDestination = null;
          clone._burrowTime = 0;
          _redAllyTick(clone, elapsed * clone.conditions._pace);
        } else if (companionConcealed(clone)) {
          _stopPetDash(clone);
          if (clone is LiteCoopFighter && clone.hired) {
            clone
              .._dashRemaining = 0
              .._windup = 0
              ..firing = false;
          }
          _followWhileHidden(clone, elapsed * clone.conditions._pace);
        } else if (clone is LiteCoopFighter && clone.hired) {
          _tickBountyFighter(clone, elapsed);
        } else if (!sheltered || !inExplorationAtrium(clone.position)) {
          _cloneTick(clone, elapsed);
        } else {
          _stopPetDash(clone);
        }
        clone.stride._track(beforeMove, clone.position, elapsed);
        if (preparing && clone.preparingPose <= 0 && clone.blocking) {
          clone._guardState.exposedFor = 1;
        }
        if (clone._swing <= 0 && clone.position != beforeMove) {
          clone._poseAim = _unit(clone.position - beforeMove);
        }
      }
      if (clone.down) {
        clone.downRemaining = max(0, clone.downRemaining - elapsed);
      }
    }
    // A destroyed obstacle can add a trap projectile while these are moving.
    // Keep new projectiles for the next simulation step.
    final projectilesAtStart = projectiles.length;
    _steerStaffShots(elapsed);
    _clashProjectiles(elapsed);
    for (var i = 0; i < projectilesAtStart; i++) {
      final shot = projectiles[i];
      _projectileTick(shot, _pocketWatchShotTime(shot, elapsed));
      if (_finishBanditCapture()) return;
      if (dead) return;
    }
    if (rescuing) _tickRescue(elapsed);
    for (final fighter in coopFighters) {
      if (fighter._rescue != null) _tickRescue(elapsed, fighter);
    }
    _tickRevivalEye();
    if (_requestBanditCapture(banditShot: false) && _finishBanditCapture())
      return;
    _tickDownedCoopPlayers();
    projectiles.removeWhere((projectile) => projectile.remaining <= 0);
    final recoveryTime = elapsed / arenaSpeed;
    _assassinRecovery(recoveryTime);
    for (final fighter in coopFighters) {
      _assassinRecovery(recoveryTime, fighter);
    }
    _tickMechanicalChickenTrial(elapsed / arenaSpeed, movement);
    final royalRescue =
        hero == LiteHero.reGoblin && hp > 0 ||
        coopFighters.any(
          (fighter) => fighter.hero == LiteHero.reGoblin && fighter.hp > 0,
        );
    clones.removeWhere(
      (clone) =>
          clone.hp <= 0 &&
          !clone.down &&
          !(royalRescue && clone.canBeRevived && clone.expiresAfter == null) &&
          !_holdCorpseForRevivalEye(clone),
    );
    _tickStareyes();
    enemies.removeWhere((enemy) => enemy.hp <= 0);
    _tickArenaEvent(elapsed);
    if (!bossRushActive && _tickDesertEyeEntrance()) return;
    _collectLoot(elapsed / arenaSpeed);
    if (!bossRushActive) this._checkGoblinEntrance();
    if (_tctMatch == null &&
        hostDown &&
        !hasControlledGhostBody() &&
        !_partyHasPendingRevivalToken &&
        coopFighters.every((fighter) => !canActAsFighter(fighter))) {
      dead = true;
      _dismissOwnerlessDemons();
      message = 'Il gruppo è caduto al piano $stage.';
    }
    if (bossRushActive) {
      if (!dead) _tickBossRush(spottingElapsed);
      return;
    }
    if (dead ||
        inBanditEscape ||
        stageClear ||
        enemies.any(
          (enemy) =>
              !isFloorMimic(enemy) &&
              !isFloorWingEnemy(enemy) &&
              !isThirdSideGuard(enemy) &&
              !_isAnnexArenaEnemy(enemy) &&
              !isPosteaGuard(enemy) &&
              !isMegaPolloInDen(enemy) &&
              !isCoopImpostor(enemy) &&
              enemy._patalpa == null,
        )) {
      return;
    }
    if (inDesertEye) {
      _completeDesertEye();
      return;
    }
    if (baghestFight) {
      _completeBaghest();
      return;
    }
    if (_completeSecretFloor() ||
        _advanceSolarEncounter() ||
        _completeActRoom() ||
        _completeThirdRoom()) {
      if (stageClear) _breakBossFloorSkull();
      return;
    }
    if (this.goblinCamp) {
      this._nextGoblinWave();
      return;
    }
    if (encounter != LiteEncounter.ordinary && !_eliteReleased) {
      _eliteReleased = true;
      final special = _specialKind(stage);
      if (special == LiteEnemyKind.luce || special == LiteEnemyKind.ombra) {
        _spawnMirrorWave(special);
      } else {
        _seatChampion(
          _spawnEnemy(special, chamberCenter),
          floorPrincipalRank: _floorPrincipalRank,
        );
      }
      message = '${special.label} entra nello scontro.';
      return;
    }
    if (isFinalFloor && !_finalBossDefeated) return;
    stageClear = true;
    _awardCombatZoneDust();
    _breakBossFloorSkull();
    _completeAssassinTrial();
    _progressQuest(2);
    if (isFinalFloor) {
      victorious = true;
      achievements.add('campagna-completata');
      message = '${_specialKind(stage).label} sconfitto. Campagna completata.';
      return;
    }
    if (biome == LiteBiome.campo) achievements.add('scostubandito-sblocco');
    final trial = arenaTrial;
    if (trial != null && _trialEarned) {
      obser += trial.obser;
      for (final fighter in coopFighters) {
        fighter.obser += trial.obser;
      }
      message =
          '${trial.label} superata · +${trial.obser} Obser per combattente.';
    } else {
      message = trial == null
          ? 'Piano completato. R presso il mercante o il portale.'
          : 'Tempo scaduto. Piano completato, premio extra perso.';
    }
    _offerPowers();
  }

  double _guestWeaponDamage(LiteCoopFighter fighter, LiteWeapon item) =>
      (8 +
              item.damageBonus.toDouble() +
              fighter.permanentDamage +
              2 * (fighter.level - 1)) *
          (1 + .04 * effectiveForgeRank(item, fighter)) *
          _swordFusionDamage(item, fighter) *
          fighter.supply._reysercthWeaponScale *
          _assassinDamageScale(fighter.hero, item) *
          (fighter.hero == LiteHero.cavaliereLunare &&
                  item.moveset == LiteWeapon.spadaScudo
              ? 2
              : 1) +
      _attributeDamage(fighter);

  double _damageFor(LiteWeapon item) =>
      (8 +
              2.0 * (level - 1) +
              item.damageBonus +
              _permanent(LitePermanentUpgrade.danni)) *
          (1 + _power(LitePowerUp.lama)) *
          (1 + .04 * effectiveForgeRank(item)) *
          _swordFusionDamage(item) *
          supply._reysercthWeaponScale *
          _assassinDamageScale(hero, item) *
          (hero == LiteHero.cavaliereLunare && item == LiteWeapon.spadaScudo
              ? 2
              : 1) +
      _attributeDamage();

  double _weaponRecovery(LiteWeapon item, double openCooldown, int grade) =>
      item.cooldown *
      (openCooldown > openRecoveryFor(grade) - 4
          ? 1 - _power(LitePowerUp.risonanza)
          : 1);

  bool _staffShock(
    Point<double> source,
    double damage, {
    int? sourceFighterId,
    int? sourceCloneId,
  }) {
    final attacker = sourceCloneId ?? sourceFighterId;
    LiteEnemy? target;
    var nearest = staffShockRadius * staffShockRadius;
    for (final enemy in enemies) {
      if (enemy.hp <= 0 || _enemyIntangible(enemy)) continue;
      final distance = _distanceSquared(source, enemy.position);
      if (distance > nearest || _lineBlocked(source, enemy.position)) continue;
      target = enemy;
      nearest = distance;
    }
    if (target == null) return false;
    target
      ..shockRemaining = staffShockSlow
      ..shockSource = source;
    _hitEnemy(
      target,
      damage,
      ownerCanHeal: attacker == null,
      sourceCloneId: attacker,
      hitElement: _LiteHitElement.magic,
    );
    final pool = drownedPoolAt(target.position);
    if (pool >= 0) {
      final branch = enemies
          .where(
            (enemy) =>
                enemy != target &&
                enemy.hp > 0 &&
                !_enemyIntangible(enemy) &&
                enemy.position.distanceTo(target!.position) <= 2.6 &&
                drownedPoolAt(enemy.position) == pool &&
                !_lineBlocked(target.position, enemy.position),
          )
          .firstOrNull;
      if (branch != null) {
        branch
          ..shockSource = target.position
          ..shockRemaining = staffShockSlow;
        _hitEnemy(
          branch,
          damage * .55,
          ownerCanHeal: attacker == null,
          sourceCloneId: attacker,
          hitElement: _LiteHitElement.magic,
        );
      }
    }
    return true;
  }

  bool attack(Point<double> target) {
    if (briganteTrapMoving(0) ||
        _fayrekFlights.containsKey(0) ||
        conditions.frozen) {
      return false;
    }
    if (isGhost()) return ghostPunch(target);
    if (hasLooseRock()) return throwLooseRock(target);
    wakeIdleScene();
    if (banditRopes() > 0 ||
        finished ||
        gripRemaining() > 0 ||
        _night.bat > 0 ||
        _night.stun > 0 ||
        hostDown ||
        shopOpen ||
        rescuing ||
        _attackCooldown > 0 ||
        _windup > 0 ||
        clashDashing ||
        (weapon == LiteWeapon.pistolaRicognitore && !_pistolReady()) ||
        (weapon.moveset == LiteWeapon.chakram && !_chakramReady())) {
      return false;
    }
    if (weapon.moveset == LiteWeapon.arco &&
        !(hero == LiteHero.guardianoSolare && _night.solarMace > 0)) {
      if (reloading) return false;
      if (_arrows == 0) {
        message = 'Faretra vuota. R per ricaricare.';
        return false;
      }
      _arrows--;
    }
    if (blocking) _block.exposedFor = 1;
    _openAssassinBox();
    lookAt(target);
    final speed = attributeAttackSpeed();
    _secondBladeReleasedAt = null;
    _strikeDirection = aim;
    if (hero == LiteHero.guardianoSolare && _night.solarMace > 0) {
      _attackCooldown = .72 / speed;
      _melee(
        position,
        aim,
        LiteWeapon.guanti,
        23 + level * 1.9 + _attributeDamage(),
        reach: 2.65 * attributeAttackReach(),
        minDot: .22,
      );
      _weaponReleasedAt = time;
      _swingClownHammer(position, aim);
      if (!clashDashing) _castFusedAttack(position, aim);
      return true;
    }
    if (hero.bodyOnly) {
      _attackCooldown = hero.bodyAttackRecovery / speed;
      _weaponReleasedAt = time;
      _swingClownHammer(position, aim);
      _bodyStrike(hero, position, aim, level, null);
      return true;
    }
    if (_animalStrike(hero, position, aim, level, null)) {
      _attackCooldown = .42 / speed;
      _weaponReleasedAt = time;
      _swingClownHammer(position, aim);
      if (!clashDashing) _castFusedAttack(position, aim);
      return true;
    }
    if (hero == LiteHero.slimeBlu && weapon.moveset == LiteWeapon.guanti) {
      _attackCooldown = .58 / speed;
      _melee(
        position,
        aim,
        LiteWeapon.guanti,
        9 + level.toDouble() + _attributeDamage(),
        reach: 2.15 * attributeAttackReach(),
        minDot: .1,
      );
      _weaponReleasedAt = time;
      _swingClownHammer(position, aim);
      if (!clashDashing) _castFusedAttack(position, aim);
      return true;
    }
    if (hero == LiteHero.doppelganger) {
      _attackCooldown = (_mimic == null ? .64 : .82) / speed;
      _mimicStrike(_mimic, position, aim, null);
      _weaponReleasedAt = time;
      _swingClownHammer(position, aim);
      if (!clashDashing) _castFusedAttack(position, aim);
      return true;
    }
    _weaponReleasedAt = weapon.chargeSeconds == 0 ? time : null;
    _attackCooldown =
        (weapon == LiteWeapon.pistolaRicognitore
            ? _pistolRecovery()
            : _weaponRecovery(weapon, openCooldown, openGrade)) /
        speed;
    switch (weapon.moveset) {
      case LiteWeapon.doppieLame:
        _withLusierVolley(position, aim, null, () {
          if (hero == LiteHero.assassino && weapon == LiteWeapon.doppieLame) {
            _assassinBlade(position, aim, null, followThrough: false);
          } else {
            _melee(position, aim, weapon, _damageFor(weapon) * .56);
          }
          if (!clashDashing) _castFusedAttack(position, aim);
        });
        _swingClownHammer(position, aim);
        if (clashDashing) return true;
        final reposition = _lastMove == const Point<double>(0, 0)
            ? aim
            : _lastMove;
        _windup = .11 / speed;
        _beginTravel(reposition, 1.05, _windup, null);
      default:
        _windup = weapon.chargeSeconds / speed;
        if (_windup == 0) {
          _releaseWeaponWithFusion(position, aim);
        }
    }
    return true;
  }

  void _releaseWeaponWithFusion(Point<double> from, Point<double> facing) {
    _withLusierVolley(from, facing, null, () {
      final firstShot = projectiles.length;
      _weaponAction(from, facing, weapon, _damageFor(weapon));
      if (!clashDashing) _castFusedAttack(from, facing, null, firstShot);
    });
    _swingClownHammer(from, facing);
  }

  void _weaponAction(
    Point<double> source,
    Point<double> direction,
    LiteWeapon equipped,
    double damage, {
    bool ownerCanHeal = true,
    int? sourceCloneId,
    bool continuesChakramVolley = false,
  }) {
    final item = equipped.moveset;
    final firstShot = projectiles.length;
    final fighter = ownerCanHeal ? null : _coopFighterById(sourceCloneId);
    final kit = ownerCanHeal ? supply : fighter?.supply;
    final rangeScale = ownerCanHeal || fighter != null
        ? _weaponRangeScale(fighter)
        : 1.0;
    if (kit?.fed(LiteRestItem.stufato, stage) == true) damage *= 1.20;
    if (equipped == LiteWeapon.stareyes) {
      if (kit != null &&
          (fighter?.ownedWeapons ?? ownedWeapons).contains(equipped)) {
        _chargeStareyes(source, direction, damage, fighter, kit);
      }
      _melee(
        source,
        direction,
        equipped,
        damage,
        ownerCanHeal: ownerCanHeal,
        sourceCloneId: sourceCloneId,
        reach: equipped.range * rangeScale,
      );
      return;
    }
    if (item == LiteWeapon.chakram) {
      _launchChakrams(
        equipped,
        source,
        direction,
        damage,
        rangeScale,
        ownerCanHeal,
        sourceCloneId,
        continuesChakramVolley: continuesChakramVolley,
      );
      for (var i = firstShot; i < projectiles.length; i++) {
        projectiles[i].lusierVolley = _activeLusierAttack;
      }
      return;
    }
    if (item == LiteWeapon.fucileScostubandito) {
      final buttRange = 2.0 * rangeScale;
      if (enemies.any(
        (enemy) =>
            enemy.hp > 0 &&
            _inArc(
              source,
              direction,
              enemy.position,
              buttRange + enemy.radius,
              minDot: .60,
            ) &&
            !_lineBlocked(source, enemy.position),
      )) {
        _melee(
          source,
          direction,
          item,
          damage,
          reach: buttRange,
          minDot: .60,
          ownerCanHeal: ownerCanHeal,
          sourceCloneId: sourceCloneId,
        );
        return;
      }
      _encounterNoise(source, 12);
      final skills = ownerCanHeal ? _bandit : _banditForFighter(sourceCloneId);
      final infused = (skills?.rounds ?? 0) > 0;
      if (infused) skills!.rounds--;
      final critical = infused && _rng.nextInt(4) == 0;
      projectiles.add(
        LiteProjectile(
          position: source,
          direction: direction,
          speed: 26,
          remaining: item.range * rangeScale,
          damage: damage * (critical ? 1.5 : 1),
          ownerCanHeal: ownerCanHeal,
          sourceCloneId: sourceCloneId,
          kind: critical
              ? LiteProjectileKind.rifleCritical
              : LiteProjectileKind.rifleBullet,
        )..lusierVolley = _activeLusierAttack,
      );
      return;
    }
    if (item == LiteWeapon.pistolaRicognitore) {
      if (kit == null || !_pistolReady(fighter)) return;
      kit._pistolSpent++;
      if (pistolRounds(fighter) == 0) kit._pistolReload = 1.1;
      _encounterNoise(source, 3.5);
    }
    if (item == LiteWeapon.spadaScudo ||
        item == LiteWeapon.guanti ||
        item == LiteWeapon.piccaOssidiana) {
      _melee(
        source,
        direction,
        item,
        damage,
        minDot: item.thrustArc,
        reach: equipped == item ? null : equipped.range * rangeScale,
        push: equipped == LiteWeapon.cheleRasvyr ? 1.45 : 0,
        ownerCanHeal: ownerCanHeal,
        sourceCloneId: sourceCloneId,
      );
      return;
    }
    if (item == LiteWeapon.doppieLame) {
      _melee(
        source,
        direction,
        item,
        damage * .56,
        ownerCanHeal: ownerCanHeal,
        sourceCloneId: sourceCloneId,
      );
      if (fighter?.clashDashing == true) return;
      _melee(
        source,
        direction,
        item,
        damage * .56,
        ownerCanHeal: ownerCanHeal,
        sourceCloneId: sourceCloneId,
      );
      return;
    }
    if (equipped == LiteWeapon.spadoneBrigante &&
        (ownerCanHeal ? hero : fighter?.hero) == LiteHero.brigantePet &&
        !_attackableCreatures.any((enemy) => enemy.hp > 0 &&
            !_enemyIntangible(enemy) &&
            _inArc(source, direction, enemy.position,
                equipped.range * rangeScale + enemy.radius, minDot: .10) &&
            !_lineBlocked(source, enemy.position))) {
      _encounterNoise(source, 12);
      // Reuse the approved pistol cel for the release.
      if (fighter == null) {
        _springPose = .17;
      } else {
        fighter._springPose = .17;
      }
      _fireBrigantePistol(source, direction, LiteBrigante.pistolRange * rangeScale,
          damage * .75, ownerCanHeal, sourceCloneId);
      return;
    }
    if (equipped == LiteWeapon.spadoneBrigante || equipped == LiteWeapon.spadoneHires) {
      _melee(
        source,
        direction,
        equipped,
        damage,
        ownerCanHeal: ownerCanHeal,
        sourceCloneId: sourceCloneId,
        reach: equipped.range * rangeScale,
        minDot: .10,
      );
      return;
    }
    if (item == LiteWeapon.falceRunica) {
      final clashed = _melee(
        source,
        direction,
        item,
        damage,
        ownerCanHeal: ownerCanHeal,
        sourceCloneId: sourceCloneId,
        minDot: .10,
      );
      if (clashed) return;
    }
    final staffHero = ownerCanHeal ? hero : fighter?.hero;
    final pyrelStaff =
        equipped == LiteWeapon.scettro &&
        (staffHero ?? _contractFighterById(sourceCloneId ?? -1)?.hero) ==
            LiteHero.pyrel;
    final forgeRank = kit?.forgeRank(equipped) ?? 0;
    projectiles.add(
      LiteProjectile(
          position: source,
          direction: direction,
          speed: switch (item) {
            LiteWeapon.arco => 23,
            LiteWeapon.fucileScostubandito => 26,
            LiteWeapon.pistolaRicognitore => 25,
            LiteWeapon.carabinaImpulsi => 30,
            LiteWeapon.balestraRunica => 29,
            LiteWeapon.falceRunica => 12,
            LiteWeapon.chakram => 21,
            _ => 15,
          },
          remaining:
              (item == LiteWeapon.falceRunica
                  ? LiteWeapon.scytheReturnRange
                  : equipped.range) *
              rangeScale,
          damage: switch (item) {
            LiteWeapon.scettro => damage * (1 + magicBonus),
            LiteWeapon.falceRunica => damage * .50,
            _ => damage,
          },
          magic: item == LiteWeapon.scettro,
          boomerang: item.returns,
          ownerCanHeal: ownerCanHeal,
          ignites:
              pyrelStaff &&
              _rng.nextInt(100) <
                  _pyrelBurnChance(LiteEmberSentinel.fireChance),
          kind: switch (equipped) {
            LiteWeapon.scettro when pyrelStaff => LiteProjectileKind.fireball,
            LiteWeapon.scettro when staffHero == LiteHero.curatorePeste =>
              LiteProjectileKind._plagueDartAt(forgeRank),
            LiteWeapon.vergaCorvina => LiteProjectileKind.inkEmber,
            _ => switch (item) {
              LiteWeapon.falceRunica => LiteProjectileKind.scythe,
              LiteWeapon.chakram => LiteProjectileKind.chakram,
              LiteWeapon.fucileScostubandito ||
              LiteWeapon.pistolaRicognitore => LiteProjectileKind.rifleBullet,
              LiteWeapon.carabinaImpulsi => LiteProjectileKind.pulse,
              LiteWeapon.balestraRunica => LiteProjectileKind.frostBolt,
              _ => LiteProjectileKind.normal,
            },
          },
          sourceCloneId: sourceCloneId,
          relicWeapon: equipped._thrownRelic,
        )
        ..lusierVolley = _activeLusierAttack
        .._staffSeek = _LiteStaffSeek.start(equipped, forgeRank),
    );
  }

  _LiteBanditSkills? _banditForFighter(int? id) => id == null
      ? null
      : coopFighters
            .where(
              (fighter) =>
                  fighter.id == id && fighter.hero == LiteHero.scostubandito,
            )
            .firstOrNull
            ?._bandit;

  bool _melee(
    Point<double> origin,
    Point<double> direction,
    LiteWeapon item,
    double damage, {
    bool ownerCanHeal = true,
    int? sourceCloneId,
    double minDot = .38,
    double? reach,
    bool royalCombo = false,
    double push = 0,
    double rearReach = 0,
    bool canClash = true,
    int? ignoredEnemyId,
  }) {
    final fighter = ownerCanHeal ? null : _coopFighterById(sourceCloneId);
    final range =
        reach ??
        (ownerCanHeal || fighter != null
            ? weaponReach(item, fighter)
            : item.range);
    bool withinBlade(Point<double> target, double radius) =>
        _inArc(origin, direction, target, range + radius, minDot: minDot) ||
        rearReach > 0 &&
            (_distanceSquared(origin, target) <= .04 ||
                _inArc(
                  origin,
                  direction * -1.0,
                  target,
                  rearReach + radius,
                  minDot: minDot,
                ));

    if (canClash &&
        (ownerCanHeal ||
            fighter != null &&
                fighter.connected &&
                fighter.hp > 0 &&
                !fighter.clashDashing &&
                !_dashLandings.containsKey(fighter.id))) {
      for (final enemy in enemies) {
        if (enemy.id == ignoredEnemyId ||
            enemy.hp <= 0 ||
            _enemyIntangible(enemy) ||
            enemy.windup <= 0 ||
            enemy.windup > _clashWindow ||
            _usesRangedWeapon(enemy) ||
            enemy.mirror?.chargingVerdict == true) {
          continue;
        }
        final posteaAttack = _activePosteaOrganization?.guards[enemy.id]?.attack;
        if (posteaAttack == _PosteaGuardAttack.burst ||
            posteaAttack == _PosteaGuardAttack.fan) {
          continue;
        }
        final enemyRange = enemy.mirror?.weapon.range ??
            (1.35 + enemy.radius) *
                (fighter == null ? 1 : enemy.profile?.reachScale ?? 1);
        final clashReach = enemyRange +
            (fighter == null ? _playerRadius : enemy.mirror == null ? 0 : .35);
        if (_distanceSquared(origin, enemy.position) >
                _square(clashReach) ||
            !withinBlade(enemy.position, enemy.radius) ||
            !_meleeThreatensPlayer(
              enemy,
              enemyRange,
              fighter?.position ?? position,
            )) {
          continue;
        }
        _encounterNoise(origin, 9);
        _startClashDash(enemy, fighter);
        return true;
      }
    }
    if (canClash &&
        _interceptWithMelee(origin, direction, range, minDot: minDot)) {
      return true;
    }
    if (_activePinata case final event?
        when damage > 0 &&
            (ownerCanHeal || fighter != null) &&
            _validFieldParticipant(fighter) &&
            withinBlade(event.position, .55) &&
            !_lineBlocked(origin, event.position)) {
      _scorePinata(event, fighter?.id ?? 0);
    }
    _tctMelee(origin, withinBlade, damage, sourceCloneId);
    var guardStrike = false;
    for (final enemy in _attackableCreatures) {
      final hitPoint = enemy.closestHitboxPoint(origin);
      if (enemy.id == ignoredEnemyId ||
          enemy.hp <= 0 ||
          !(enemy.burrow != null && enemy.hitboxContains(origin)) &&
              !withinBlade(hitPoint, enemy.hitboxRadius)) {
        continue;
      }
      if (_lineBlocked(origin, hitPoint)) continue;
      if (_enemyIntangibility(enemy) case final reason?) {
        if (ownerCanHeal || fighter != null) _recordIntangible(enemy, reason);
        continue;
      }
      if (!guardStrike &&
          item == LiteWeapon.spadoneBrigante &&
          (ownerCanHeal || fighter != null) &&
          enemies.contains(enemy)) {
        guardStrike = true;
      }
      _hitEnemy(
        enemy,
        damage,
        ownerCanHeal: ownerCanHeal,
        sourceCloneId: sourceCloneId,
        impactFrom: origin,
        targetedBoarBelly: enemy._strikeLineTouchesBelly(origin, direction, range) &&
            !_lineBlocked(origin, enemy.boarBelly),
        launch: push,
        forceImpact:
            item == LiteWeapon.guanti || item == LiteWeapon.fucileScostubandito,
      );
      if (royalCombo && enemy.hp > 0) {
        enemy.stunned = enemy.kind.boss
            ? .3
            : enemy.kind.elite
            ? .6
            : .9;
        enemy.windup = 0;
      }
    }
    if (guardStrike) _briganteGuardStrike(origin, direction, fighter);
    for (final clone in clones) {
      if (clone.corrupted &&
          clone.hp > 0 &&
          withinBlade(clone.position, .26) &&
          !_lineBlocked(origin, clone.position)) {
        _hitRedAlly(clone, damage);
      }
    }
    for (final wall in [...obstacles]) {
      if (wall.breakable && withinBlade(wall.center, 0)) {
        _breakObstacle(
          wall,
          damage,
          origin,
          partyAttack: ownerCanHeal || _coopFighterById(sourceCloneId) != null,
          sourceCloneId: sourceCloneId,
        );
      }
    }
    return false;
  }

  bool _meleeThreatensPlayer(
    LiteEnemy enemy,
    double range,
    Point<double> at,
  ) {
    if (_lineBlocked(enemy.position, at)) return false;
    final mirror = enemy.mirror;
    if (mirror == null) return true;
    return _inArc(
      enemy.position,
      _unit((enemy.attackTarget ?? position) - enemy.position),
      at,
      range + _playerRadius,
    );
  }

  bool _counterClash(
    LiteEnemy enemy,
    double reach, {
    Point<double>? direction,
    double minDot = .38,
  }) {
    if (_enemyIntangible(enemy)) return false;

    bool canClash(double windup, LiteWeapon item) =>
        windup > 0 &&
        windup <= _clashWindow &&
        (item.moveset == LiteWeapon.guanti ||
            item.moveset == LiteWeapon.doppieLame ||
            item == LiteWeapon.piccaOssidiana);

    if (!clashDashing &&
        canClash(_windup, weapon) &&
        _distanceSquared(enemy.position, position) <=
            _square(reach + _playerRadius) &&
        _meleeThreatensPlayer(enemy, reach, position) &&
        _inArc(
          position,
          _strikeDirection,
          enemy.position,
          weaponReach(weapon) + enemy.radius,
        )) {
      _startClashDash(enemy);
      return true;
    }
    for (final fighter in coopFighters) {
      if (!fighter.connected ||
          fighter.hp <= 0 ||
          fighter.clashDashing ||
          _dashLandings.containsKey(fighter.id) ||
          !canClash(fighter._windup, fighter.weapon) ||
          _lineBlocked(enemy.position, fighter.position) ||
          (direction == null
              ? _distanceSquared(enemy.position, fighter.position) >
                  _square(reach)
              : !_inArc(
                  enemy.position,
                  direction,
                  fighter.position,
                  reach + .35,
                  minDot: minDot,
                )) ||
          !_inArc(
            fighter.position,
            fighter._strike,
            enemy.position,
            weaponReach(fighter.weapon, fighter) + enemy.radius,
          )) {
        continue;
      }
      _startClashDash(enemy, fighter);
      return true;
    }
    return false;
  }

  void _startClashDash(LiteEnemy enemy, [LiteCoopFighter? fighter]) {
    final at = fighter?.position ?? position;
    var towards = _unit(enemy.position - at);
    if (towards == const Point<double>(0, 0)) towards = fighter?.aim ?? aim;
    _recordImpact(
      LiteImpactTarget.clash,
      enemy.id,
      (enemy.position + at) * .5,
    );
    if (fighter == null) {
      aim = _strikeDirection = towards;
      _windup = 0;
      _attackCooldown = max(_attackCooldown, .30);
      _clashRemaining = clashDashDuration;
      _invulnerability = max(_invulnerability, clashDashDuration);
      _burstTime = clashDashDuration;
      _burstSpeed = 10.5;
      _burstDirection = towards * -1.0;
    } else {
      fighter
        ..aim = towards
        .._strike = towards
        .._windup = 0
        .._assassinSideBlade = 0
        ..cooldown = max(fighter.cooldown, .30)
        .._clashRemaining = clashDashDuration
        .._protectMovement(clashDashDuration)
        .._dashRemaining = clashDashDuration
        .._dashSpeed = 10.5
        .._dashDirection = towards * -1.0;
    }
    if (_activePosteaOrganization?.guards[enemy.id] case final guard?) {
      guard.stop();
      enemy.attackTarget = null;
    }
    enemy.windup = 0;
    enemy._fayrekReleasedAttack = null;
    enemy.cooldown = max(enemy.cooldown, .52);
    enemy.clashRemaining = clashDashDuration;
    enemy.clashDirection = towards;
    _beginBurstTrace(LiteBurstKind.clash, clashDashDuration, fighter: fighter);
    _burstTraces[-enemy.id] = LiteBurstTrace._(
      LiteBurstKind.clash,
      time,
      clashDashDuration,
      towards,
      enemy.position,
      [enemy.position],
    );
  }

  bool _lineBlocked(
    Point<double> from,
    Point<double> to, {
    bool ignoreBreakable = false,
    bool ignoreAmphorae = false,
    double radius = .12,
    bool overGaps = false,
    LiteObstacle? ignoredWall,
  }) {
    final dx = to.x - from.x;
    final dy = to.y - from.y;
    final count = (sqrt(dx * dx + dy * dy) / .25).ceil();
    if (count <= 2 || !usesSuspendedFloor || overGaps) {
      for (var i = 1; i < count; i++) {
        final fraction = i / count;
        if (_blockedAt(
          from.x + dx * fraction,
          from.y + dy * fraction,
          radius,
          ignoreBreakable: ignoreBreakable,
          ignoreAmphorae: ignoreAmphorae,
          overGaps: overGaps,
          ignoredWall: ignoredWall,
        )) {
          return true;
        }
      }
      return false;
    }

    final left = min(from.x, to.x) - radius;
    final top = min(from.y, to.y) - radius;
    final right = max(from.x, to.x) + radius;
    final bottom = max(from.y, to.y) + radius;
    final checkBounds = left < 0 || top < 0 || right > width || bottom > height;
    final singleSlab = suspendedPlatforms.any(
      (slab) =>
          left >= slab.left &&
          top >= slab.top &&
          right <= slab.right &&
          bottom <= slab.bottom,
    );
    final candidateWalls = [
      for (final wall in obstacles)
        if (!identical(wall, ignoredWall) &&
            (!ignoreBreakable || !wall.breakable) &&
            (!ignoreAmphorae || wall.amphoraObser == null) &&
            wall.left <= right &&
            wall.left + wall.width >= left &&
            wall.top <= bottom &&
            wall.top + wall.height >= top)
          wall,
      if (secretMaze case final maze?)
        for (final wall in maze.wallsIn(left, top, right, bottom))
          if (!identical(wall, ignoredWall)) wall,
    ];
    if (singleSlab && !checkBounds && candidateWalls.isEmpty) return false;
    for (var i = 1; i < count; i++) {
      final fraction = i / count;
      final x = from.x + dx * fraction;
      final y = from.y + dy * fraction;
      if (checkBounds &&
          (x - radius < 0 ||
              y - radius < 0 ||
              x + radius > width ||
              y + radius > height)) {
        return true;
      }
      if (!singleSlab && !_supportedBySuspendedFloor(x, y, radius)) return true;
      for (final wall in candidateWalls) {
        if (wall._intersects(x, y, radius * radius)) return true;
      }
    }
    return false;
  }

  static bool _inArc(
    Point<double> from,
    Point<double> direction,
    Point<double> target,
    double range, {
    double minDot = .38,
  }) {
    if (_distance(from, target) > range) return false;
    final delta = _unit(target - from);
    return direction.x * delta.x + direction.y * delta.y > minDot;
  }

  bool dash(Point<double> target) {
    if (isGhost()) return dashGhostBody(target);
    if (soloOpenCanResume &&
        openScene!.remaining <= 1e-9 &&
        !finished &&
        !hostDown &&
        !shopOpen) {
      // Resume the final pose even if the dash itself is still unavailable.
      _openScenes.clear();
    }
    if (briganteTrapMoving(0) || conditions.frozen) return false;
    wakeIdleScene();
    if (_banditEscape?.launches.containsKey(0) == true ||
        _fayrekFlights.containsKey(0) ||
        banditRopes() > 0 ||
        finished ||
        hostDown ||
        shopOpen ||
        _dashCooldown > 0 ||
        _burstTime > 0 ||
        (soloOpenFrozen && !soloOpenCanResume)) {
      return false;
    }
    if (soloOpenCanResume) _openScenes.clear();
    _openAssassinBox();
    if (_tryPadDash(target)) {
      _activateAssassinVeil();
      return true;
    }
    lookAt(target);
    _burstDirection = _lastMove == const Point<double>(0, 0) ? aim : _lastMove;
    _burstSpeed = 14 * supply._raysertchDashSpeed;
    _burstTime = .19;
    _dashCooldown = 1.1;
    _beginBurstTrace(
      _bandit.dodgeReady ? LiteBurstKind.phase : LiteBurstKind.dash,
      _burstTime,
    );
    if (_bandit.dodgeReady) {
      _bandit.dodgeReady = false;
      _invulnerability = max(_invulnerability, _burstTime);
    }
    _activateAssassinVeil();
    return true;
  }

  bool useOpen(Point<double> target) => _useOpen(target, null);

  bool _useOpen(Point<double> target, LiteCoopFighter? fighter) {
    if (isGhost(fighter)) return _useGhostBodyOpen(target, fighter);
    if (briganteTrapMoving(fighter?.id ?? 0) ||
        (fighter?.conditions ?? conditions).frozen)
      return false;
    if (banditRopes(fighter) > 0 ||
        soloOpenFrozen ||
        openProtects(fighter?.id ?? 0))
      return false;
    final character = fighter?.hero ?? hero;
    final available = fighter?.oculum ?? oculum;
    if (finished ||
        shopOpen ||
        restHub ||
        (fighter == null
            ? hostDown || clashDashing
            : fighter.hp <= 0 || fighter.clashDashing) ||
        openRoomsRemaining(fighter) > 0 ||
        available < granSummonCost) {
      return false;
    }
    final source = fighter?.position ?? position;
    final ownerId = fighter?.id ?? 0;
    wakeIdleScene(ownerId);
    _activatePocketWatch(fighter);
    final characterLevel = fighter?.level ?? level;
    _openAssassinBox(fighter);
    final grade = openGradeFor(characterLevel);
    final aimed = _unit(target - source);
    final direction = aimed.magnitude > 0 ? aimed : fighter?.aim ?? aim;
    switch (character) {
      case LiteHero.scostubanditoErrato || LiteHero.scostubanditoVeteranoErrato:
        _erratoOpen(character, source, direction, fighter);
      case LiteHero.moscaCampana ||
          LiteHero.armadilloCorazzato ||
          LiteHero.pustryth:
        _bestiaryHeroMove(character, source, direction, fighter, open: true);
      case LiteHero.solrel:
        _solrelHeroAttack(source, direction, fighter, opening: true);
      case LiteHero.gablyn || LiteHero.funerys:
        _frontierHeroMove(
          character,
          source,
          direction,
          fighter,
          powerful: true,
        );
      case LiteHero.ragnoSaldatore ||
          LiteHero.rasvyr ||
          LiteHero.lupoDiVaitern ||
          LiteHero.pysciwarden ||
          LiteHero.lusierTre:
        _milestoneHeroMove(
          character,
          source,
          direction,
          fighter,
          powerful: true,
        );
      case LiteHero.vesanybel || LiteHero.aerovyr || LiteHero.vedettaEiva:
        _thirdHeroMove(
          character,
          source,
          direction,
          fighter,
          grade,
          open: true,
        );
      case LiteHero.demoneMinore ||
          LiteHero.demoneIntermedio ||
          LiteHero.demoneMaggiore ||
          LiteHero.diavolo:
        _infernalMove(character, source, direction, fighter, grade, open: true);
      case LiteHero.fabbro:
        _armory(source, ownerId, grade);
      case LiteHero.brigantePet:
        _briganteSlam(source, fighter, grade);
      case LiteHero.hires:
        _encounterNoise(source, 11);
        _forgeQuake(
          source,
          (22.0 + 6 * grade + characterLevel) * openPower,
          fighter?.id,
          radius: 3.6 + grade * .45,
          push: 2.4,
        );
      case LiteHero.guardiaSolare || LiteHero.aberrazioneSolare:
        _solarPlayerGuard(
          character,
          source,
          direction,
          fighter,
          grade,
          open: true,
        );
      case LiteHero.eliteSolare:
        _fireSun(
          source,
          direction,
          (28 + grade * 7) * openPower,
          owner: fighter?.id,
          ray: true,
        );
      case LiteHero.guardianoSolare:
        (fighter?._night ?? _night).solarMace = (4 + grade) * openPower;
      case LiteHero.pollo || LiteHero.polloMeccanico:
        final mechanical = character == LiteHero.polloMeccanico;
        _throwEggs(
          source,
          direction,
          fighter?.id,
          damage: (mechanical ? 24 + 6 * grade : 16 + 5 * grade) * openPower,
          spread: .31,
          mechanical: mechanical,
        );
        if (mechanical) {
          if (fighter == null) {
            _springPose = .34;
          } else {
            fighter._springPose = .34;
          }
        }
      case LiteHero.raganella:
        final landed = _playableShadowStep(
          source,
          direction,
          fighter,
          distance: 3.9 + grade * .38,
          protection: .4,
        );
        _openBurst(
          landed,
          2.65,
          (18 + grade * 6) * openPower,
          ownerId,
          push: 1.2,
        );
      case LiteHero.pipistrello:
        final landed = _playableShadowStep(
          source,
          direction,
          fighter,
          distance: 4.8 + grade * .4,
          protection: .85,
        );
        _openBurst(
          landed,
          3.3,
          (13 + grade * 6) * openPower,
          ownerId,
          push: 1.3,
        );
      case LiteHero.evasore:
        final duration = .48 + .10 * (grade - 1);
        final speed = 20.0 + (grade - 1) * 2;
        if ((fighter?._dashRemaining ?? _burstTime) > 0) return false;
        if (fighter == null) {
          aim = _burstDirection = direction;
          _burstSpeed = speed;
          _burstTime = duration;
          _invulnerability = max(_invulnerability, duration * openPower);
        } else {
          fighter
            ..aim = direction
            .._dashDirection = direction
            .._dashSpeed = speed
            .._dashRemaining = duration
            .._protectMovement(duration * openPower);
        }
        _beginBurstTrace(LiteBurstKind.open, duration, fighter: fighter);
      case LiteHero.assassino:
        _assassinOpen(source, direction, fighter, grade);
      case LiteHero.duplicatore:
        final occupied = clones
            .where(
              (ally) =>
                  ally is! LiteCoopFighter &&
                  ally.ownerId == ownerId &&
                  ally.companion == null,
            )
            .length;
        final count = min(grade == 3 ? 3 : 2, 3 - occupied);
        if (count <= 0) return false;
        final flank = Point(-direction.y, direction.x) * 1.3;
        for (var i = 0; i < count; i++) {
          final beside = switch (i) {
            0 => source + flank,
            1 => source - flank,
            _ => source + direction * 1.3,
          };
          clones.add(
            LiteClone(
              _safePoint(beside, .35, source),
              22.0 + grade * 7,
              fighter?.weapon ?? weapon,
              expiresAfter: 10.0 + grade * 2,
              damageScale: (1 + grade * .30) * openPower,
              id: _nextId++,
              ownerId: ownerId,
            ),
          );
        }
      case LiteHero.ashley:
        if ((fighter?._windup ?? _windup) > 0) return false;
        if (fighter == null) {
          aim = direction;
          _springPose = .28;
        } else {
          fighter
            ..aim = direction
            .._springPose = .28;
        }
        _melee(
          source,
          direction,
          LiteWeapon.guanti,
          (38 + 4 * characterLevel + 10 * (grade - 1)) * openPower,
          reach: 5 + .45 * (grade - 1),
          minDot: .69,
          ownerCanHeal: fighter == null,
          sourceCloneId: fighter?.id,
        );
      case LiteHero.scostubandito:
        if (!_summonCompanions(
          LiteCompanion.granScostumato,
          1,
          source,
          direction,
          ownerId,
          grade,
          damageMultiplier: openPower,
        )) {
          return false;
        }
      case LiteHero.granScostumato:
        if (!_summonCompanions(
          LiteCompanion.vedetta,
          2,
          source,
          direction,
          ownerId,
          grade,
          damageMultiplier: openPower,
        )) {
          return false;
        }
      case LiteHero.dronePostea:
        _openBurst(
          source,
          3.2 + grade * .5,
          (20 + grade * 11) * openPower,
          ownerId,
          shock: .6 + grade * .2,
        );
      case LiteHero.sentinella:
        final ward = (24 + 12 * grade) * openPower;
        if (fighter == null) {
          shield += ward;
        } else {
          fighter.shield += ward;
        }
        _openBurst(
          source,
          2.6 + grade * .35,
          (15 + grade * 7) * openPower,
          ownerId,
          push: 1.0 + grade * .4,
        );
      case LiteHero.babyForestDemon:
        _melee(
          source,
          direction,
          LiteWeapon.guanti,
          (28 + grade * 13 + 2 * characterLevel) * openPower,
          reach: 3.9 + grade * .5,
          minDot: .25,
          ownerCanHeal: false,
          sourceCloneId: fighter?.id,
        );
      case LiteHero.pyrel:
        for (final turn in [-.31, .0, .31]) {
          _launchFireball(
            source,
            _rotate(direction, turn),
            (17 + grade * 5) * openPower,
            2 + grade,
            fighter?.id,
            burnChance: _pyrelBurnChance(LiteEmberSentinel.fireChance),
          );
        }
      case LiteHero.lithra:
        for (final turn in [-.32, .0, .32]) {
          _fissure(
            source,
            _rotate(direction, turn),
            6 + grade * .7,
            (17 + grade * 6) * openPower,
            fighter?.id,
          );
        }
      case LiteHero.luce:
        if (fighter == null) {
          shield += (15 + 6 * grade) * openPower;
        } else {
          fighter.shield += (15 + 6 * grade) * openPower;
        }
        _openBurst(
          source,
          3.4 + grade * .4,
          (23 + grade * 7) * openPower,
          ownerId,
          push: 1.5,
        );
      case LiteHero.ombra:
        _playableShadowStep(
          source,
          direction,
          fighter,
          distance: 4.6 + grade * .65,
          protection: 3 * openPower,
        );
      case LiteHero.veyrth:
        for (var i = 0; i < 5 + grade * 2; i++) {
          _launchSphere(
            source,
            _rotate(direction, i * 2 * pi / (5 + grade * 2)),
            (12 + grade * 3) * openPower,
            fighter?.id,
          );
        }
      case LiteHero.doppelganger:
        final form = fighter == null ? _mimic : fighter._mimic;
        if (form == null) return false;
        _mimicStrike(
          form,
          source,
          direction,
          fighter?.id,
          factor: (1.6 + grade * .25) * openPower,
          special: true,
        );
      case LiteHero.reGoblin:
        if (!this._goblinRetinue(source, direction, ownerId, grade))
          return false;
      case LiteHero.cavaliereLunare:
        if (!_summonCompanions(
          LiteCompanion.guardianoLunare,
          1,
          source,
          direction,
          ownerId,
          grade,
          damageMultiplier: openPower,
        ))
          return false;
      case LiteHero.slimeBlu:
        if (!this._extendAbsorption(source, direction, fighter, empower: true))
          return false;
        if (fighter == null) {
          shield += (12 + 4 * grade) * openPower;
        } else {
          fighter.shield += (12 + 4 * grade) * openPower;
        }
      case LiteHero.vampiro:
        final state = fighter?._night ?? _night;
        if (state.sanguine > 0) return false;
        state.sanguine = (5 + grade) * openPower;
        if (fighter == null) {
          hp *= 2;
        } else {
          fighter.hp *= 2;
        }
      case LiteHero.curatorePeste:
        if (fighter?.plagueForm ?? plagueForm) return false;
        final duration = plagueDurationFor(grade);
        if (fighter == null) {
          _plagueFormRemaining = duration;
          hp *= 2;
        } else {
          fighter
            .._plagueFormRemaining = duration
            ..hp *= 2;
        }
    }
    _registerOpenRoom();
    if (fighter == null) {
      _openUsedInRoom = _openCombatRooms.length;
      oculum -= granSummonCost;
      shield +=
          _power(LitePowerUp.riflusso) +
          _tctPaidBonus(LiteRestItem.sigilloDelRiflusso);
      _openCooldown = openRecoveryFor(grade);
    } else {
      fighter._openUsedInRoom = _openCombatRooms.length;
      fighter.oculum -= granSummonCost;
      fighter.shield +=
          _power(LitePowerUp.riflusso) +
          _tctPaidBonus(LiteRestItem.sigilloDelRiflusso, fighter);
      fighter._openCooldown = openRecoveryFor(grade);
    }
    _shadowRays.remove((false, ownerId));
    _openScenes.add(LiteOpenScene._(character, source, direction, ownerId));
    message = 'Open · ${character.openName}.';
    return true;
  }

  bool throwBanditBomb(Point<double> target) => _throwBanditBomb(target, null);
  bool _throwBanditBomb(Point<double> target, LiteCoopFighter? fighter) {
    if (finished ||
        (fighter == null
            ? hostDown || shopOpen || blocking || rescuing
            : fighter.blocking || fighter.hp <= 0) ||
        (fighter?.hero ?? hero) != LiteHero.scostubandito ||
        (fighter?._bombCooldown ?? _bombCooldown) > 0 ||
        (fighter?.oculum ?? oculum) < 2)
      return false;
    final from = fighter?.position ?? position;
    final delta = target - from;
    final direction = delta.magnitude > .1 ? _unit(delta) : fighter?.aim ?? aim;
    final range = delta.magnitude.clamp(2.2, 7.0);
    projectiles.add(
      LiteProjectile(
        position: from,
        direction: direction,
        speed: 11,
        remaining: range,
        damage: 25 + 2.0 * (fighter?.level ?? level),
        kind: LiteProjectileKind.bomb,
        ownerCanHeal: fighter == null,
        sourceCloneId: fighter?.id,
      ),
    );
    if (fighter == null) {
      _bombCooldown = 5.5;
      oculum -= 2;
    } else {
      fighter._bombCooldown = 5.5;
      fighter.oculum -= 2;
    }
    message = 'Bomba dello Scostubandito.';
    return true;
  }

  bool banditRifleSkill() => _armBanditRifle(null);

  bool slimeDash(Point<double> target) => this._slimeDash(target, null);

  bool royalCall() => this._raiseByRoyalCall(null);

  bool _armBanditRifle(LiteCoopFighter? fighter) {
    final character = fighter?.hero ?? hero;
    final skills = fighter?._bandit ?? _bandit;
    if (character != LiteHero.scostubandito ||
        (fighter?.weapon ?? weapon) != LiteWeapon.fucileScostubandito ||
        finished ||
        shopOpen ||
        (fighter?.hp ?? hp) <= 0 ||
        (fighter?.oculum ?? oculum) < banditRifleCost ||
        skills.rounds > 0) {
      return false;
    }
    if (fighter == null) {
      oculum -= banditRifleCost;
    } else {
      fighter.oculum -= banditRifleCost;
    }
    skills.rounds = banditRifleCost;
    message = 'Fucile schivata · 4 colpi infusi.';
    return true;
  }

  bool _banditPunch(
    Point<double> source,
    Point<double> direction,
    _LiteBanditSkills skills,
    int level,
    int? ownerId,
  ) {
    if (skills.punchCooldown > 0) return false;
    skills.punchCooldown = springCooldown;
    final critical = _rng.nextInt(4) == 0;
    _melee(
      source,
      direction,
      LiteWeapon.guanti,
      (12 + 2.0 * level) * (critical ? 1.5 : 1),
      minDot: .70,
      ownerCanHeal: ownerId == null,
      sourceCloneId: ownerId,
    );
    message = critical ? 'Pugno critico.' : 'Prendi questo, stronzo!';
    return true;
  }

  bool special(Point<double> target) {
    if (briganteTrapMoving(0)) return false;
    if (isGhost()) return ghostTalent(target);
    wakeIdleScene();
    if (banditRopes() > 0 || finished || shopOpen || clashDashing || blocking)
      return false;
    if (hostDown) return false;
    lookAt(target);
    if (hero == LiteHero.scostubandito) {
      return _windup <= 0 && _banditPunch(position, aim, _bandit, level, null);
    }
    if (hero.specialTalent || LiteErrato.forHero(hero) != null) {
      return _npcTalent(aim, null, target: target);
    }
    if (hero == LiteHero.ashley) {
      if (_springCooldown > 0 || _windup > 0) return false;
      _springCooldown = springCooldown;
      _springPose = .28;
      _melee(
        position,
        aim,
        LiteWeapon.guanti,
        14.0 + 2 * level,
        reach: springRange,
        minDot: .86,
      );
      return true;
    }
    if (hero == LiteHero.evasore) {
      if (dodgeCharges < 1 || _burstTime > 0) return false;
      if (dodgeCharges == maxDodgeCharges) {
        _dodgeRecharge = max(1.75, 3.2 - dodgeLevel * .36);
      }
      dodgeCharges--;
      _burstDirection = _lastMove == const Point<double>(0, 0)
          ? aim
          : _lastMove;
      _burstSpeed =
          (16 + min(dodgeLevel, 3) * 1.5) * (1 + _power(LitePowerUp.passo));
      _burstTime = .21 + min(dodgeLevel, 3) * .025;
      _invulnerability = max(_invulnerability, _burstTime);
      _beginBurstTrace(LiteBurstKind.phase, _burstTime);
      return true;
    }
    final cost = _duplicate(position, aim, weapon, hp, maxHp);
    if (cost == 0) {
      message = 'Servono Vita e un posto libero per il duplicato.';
      return false;
    }
    hp -= cost;
    message = 'Duplicato evocato.';
    return true;
  }

  bool _npcTalent(
    Point<double> direction,
    LiteCoopFighter? fighter, {
    required Point<double> target,
  }) {
    if (banditRopes(fighter) > 0) return false;
    final errato = LiteErrato.forHero(fighter?.hero ?? hero);
    if (errato != null) return _raiseErratoWard(errato, fighter);
    final kit = fighter?._night ?? _night;
    if (kit.stun > 0 || kit.bat > 0) return false;
    if ((fighter?.hero ?? hero) == LiteHero.slimeBlu) {
      return this._extendAbsorption(
        fighter?.position ?? position,
        direction,
        fighter,
      );
    }
    if ((fighter?._dodgeCooldown ?? _springCooldown) > 0 ||
        (fighter?._windup ?? _windup) > 0)
      return false;
    final character = fighter?.hero ?? hero;
    if ((character == LiteHero.assassino ||
            character == LiteHero.brigantePet) &&
        (fighter?._dashRemaining ?? _burstTime) > 0) {
      return false;
    }
    final source = fighter?.position ?? position;
    final characterLevel = fighter?.level ?? level;
    final talentSteps = openGradeFor(characterLevel) - 1;
    final hiresBlast = character == LiteHero.hires
        ? _hiresBlastSite(source, target)
        : null;
    if (character == LiteHero.hires && hiresBlast == null) return false;
    if (character == LiteHero.doppelganger &&
        !_copyEnemy(source, direction, fighter))
      return false;
    if (character == LiteHero.curatorePeste &&
        !_raiseSkeletons(source, direction, fighter?.id ?? 0))
      return false;
    if (fighter == null) {
      _springCooldown = character == LiteHero.reGoblin ? 1.8 : springCooldown;
      _springPose = .28;
    } else {
      fighter
        .._dodgeCooldown = character == LiteHero.reGoblin ? 1.8 : springCooldown
        .._springPose = .28;
    }
    final owner = fighter?.id;
    switch (character) {
      case LiteHero.assassino:
        _openAssassinBox(fighter);
        _assassinLowSlash(source, direction, fighter);
        return true;
      case LiteHero.moscaCampana ||
          LiteHero.armadilloCorazzato ||
          LiteHero.pustryth:
        _bestiaryHeroMove(character, source, direction, fighter, open: false);
        return true;
      case LiteHero.solrel:
        _solrelHeroAttack(source, direction, fighter);
        return true;
      case LiteHero.gablyn || LiteHero.funerys:
        _frontierHeroMove(
          character,
          source,
          direction,
          fighter,
          powerful: false,
        );
        return true;
      case LiteHero.ragnoSaldatore ||
          LiteHero.rasvyr ||
          LiteHero.lupoDiVaitern ||
          LiteHero.pysciwarden ||
          LiteHero.lusierTre:
        _milestoneHeroMove(
          character,
          source,
          direction,
          fighter,
          powerful: false,
        );
      case LiteHero.vesanybel || LiteHero.aerovyr || LiteHero.vedettaEiva:
        _thirdHeroMove(
          character,
          source,
          direction,
          fighter,
          openGradeFor(characterLevel),
          open: false,
        );
      case LiteHero.demoneMinore ||
          LiteHero.demoneIntermedio ||
          LiteHero.demoneMaggiore ||
          LiteHero.diavolo:
        _infernalMove(
          character,
          source,
          direction,
          fighter,
          openGradeFor(characterLevel),
        );
      case LiteHero.guardiaSolare:
        _sunGlare(source, direction, owner, talentSteps);
      case LiteHero.eliteSolare:
        if (fighter == null) {
          shield += 14 + characterLevel;
        } else {
          fighter.shield += 14 + characterLevel;
        }
      case LiteHero.guardianoSolare:
        _fireSun(source, direction, 12 + characterLevel * 1.8, owner: owner);
      case LiteHero.aberrazioneSolare:
        _solarPlayerGuard(character, source, direction, fighter, talentSteps);
      case LiteHero.pollo || LiteHero.polloMeccanico:
        final mechanical = character == LiteHero.polloMeccanico;
        _throwEggs(
          source,
          direction,
          owner,
          damage: mechanical
              ? 18 + characterLevel * 1.50
              : 12 + characterLevel * 1.25,
          spread: .24,
          mechanical: mechanical,
        );
      case LiteHero.raganella:
        _melee(
          source,
          direction,
          LiteWeapon.guanti,
          14 + characterLevel * 1.2,
          ownerCanHeal: owner == null,
          sourceCloneId: owner,
          reach: 4.1,
          minDot: .82,
        );
      case LiteHero.pipistrello:
        _openBurst(
          source,
          2.65,
          10 + characterLevel * 1.25,
          owner ?? 0,
          push: .90,
        );
      case LiteHero.curatorePeste || LiteHero.doppelganger:
        return true;
      case LiteHero.reGoblin:
        _melee(
          source,
          direction,
          LiteWeapon.spadaScudo,
          15 + characterLevel * 2.0,
          reach: 3.15,
          minDot: .25,
          ownerCanHeal: owner == null,
          sourceCloneId: owner,
          royalCombo: true,
        );
        return true;
      case LiteHero.cavaliereLunare:
        return _summonCompanions(
          LiteCompanion.guardiaLunare,
          2,
          source,
          direction,
          owner ?? 0,
          fighter?.openGrade ?? openGrade,
        );
      case LiteHero.vampiro:
        final state = fighter?._night ?? _night;
        state.bat = 3;
        if (fighter == null) {
          _invulnerability = max(_invulnerability, 3);
        } else {
          fighter._shadowProtection = max(fighter._shadowProtection, 3);
        }
        message = 'Forma pipistrello · 3 s intangibile e impercettibile.';
        return true;
      case LiteHero.pyrel:
        _launchFireball(
          source,
          direction,
          18 + 2.0 * characterLevel,
          3,
          owner,
          burnChance: _pyrelBurnChance(LiteEmberSentinel.fireChance),
        );
        return true;
      case LiteHero.brigantePet:
        if (briganteOpenRemaining(fighter) > 0) {
          return _startBriganteRush(direction, fighter);
        }
        if (fighter == null) {
          _springPose = .72;
        } else {
          fighter._springPose = .72;
        }
        _briganteSlashAndShoot(source, direction, fighter);
        return true;
      case LiteHero.hires:
        _hiresBlast(hiresBlast!, fighter);
        return true;
      case LiteHero.fabbro:
        final rank = (fighter?.supply ?? supply).forgeRank(
          LiteWeapon.martelloForgia,
        );
        _forgeQuake(
          source,
          (20 + 2.2 * characterLevel) * (1 + .04 * rank),
          owner,
          radius: 5.15 + .12 * rank,
          push: 5.8 + .15 * rank,
        );
        return true;
      case LiteHero.lithra:
        _fissure(source, direction, 7, 22 + 2.0 * characterLevel, owner);
        return true;
      case LiteHero.luce:
        _melee(
          source,
          direction,
          LiteWeapon.piccaOssidiana,
          22 + 2.0 * characterLevel,
          reach: 5.2,
          minDot: .85,
          ownerCanHeal: fighter == null,
          sourceCloneId: owner,
        );
        return true;
      case LiteHero.ombra:
        _playableShadowStep(
          source,
          direction,
          fighter,
          distance: 3.25 + talentSteps * .20,
          protection: .38 + talentSteps * .05,
        );
        return true;
      case LiteHero.veyrth:
        _launchSphere(source, direction, 24 + 2.0 * characterLevel, owner);
        return true;
      default:
        break;
    }
    if (character == LiteHero.granScostumato) {
      projectiles.add(
        LiteProjectile(
          position: source,
          direction: direction,
          speed: 14,
          remaining: 15,
          damage: 24 + 3.0 * characterLevel,
          kind: LiteProjectileKind.cannon,
          sourceCloneId: fighter?.id,
        ),
      );
      return true;
    }
    if (character == LiteHero.dronePostea) {
      _droneDischarge(source, characterLevel, sourceId: fighter?.id);
      return true;
    }
    if (character == LiteHero.babyForestDemon) {
      _babyForestSwipe(
        source,
        direction,
        characterLevel,
        sourceId: fighter?.id,
      );
      return true;
    }
    _melee(
      source,
      direction,
      LiteWeapon.guanti,
      13.0 + 2 * characterLevel,
      reach: 2.8,
      minDot: .50,
      ownerCanHeal: false,
      sourceCloneId: fighter?.id,
    );
    return true;
  }

  Point<double> _rotate(Point<double> a, double theta) => Point(
    a.x * cos(theta) - a.y * sin(theta),
    a.x * sin(theta) + a.y * cos(theta),
  );

  Point<double> _playableShadowStep(
    Point<double> from,
    Point<double> direction,
    LiteCoopFighter? fighter, {
    required double distance,
    required double protection,
  }) {
    var target = from;
    for (var left = distance; left > 0; left -= .20) {
      final next = _move(target, direction * min(.20, left), _playerRadius);
      if (next == target) break;
      target = next;
    }
    final actual = target.distanceTo(from);
    if (actual < .02) return from;
    final duration = (.14 + actual * .031).clamp(.14, .34);
    _beginTravel(
      LiteRun._unit(target - from),
      actual,
      duration,
      fighter,
      protection: protection,
    );
    return target;
  }

  void _beginTravel(
    Point<double> direction,
    double distance,
    double duration,
    LiteCoopFighter? fighter, {
    double protection = 0,
  }) {
    if (_dashLandings.containsKey(fighter?.id ?? 0)) {
      return;
    }
    if (fighter == null) {
      _dashLandings.remove(0);
      _freeDashOrigins.remove(0);
      _burstDirection = direction;
      _burstSpeed = distance / duration;
      _burstTime = duration;
      _invulnerability = max(_invulnerability, protection);
    } else {
      _dashLandings.remove(fighter.id);
      _freeDashOrigins.remove(fighter.id);
      fighter
        .._dashDirection = direction
        .._dashSpeed = distance / duration
        .._dashRemaining = duration
        .._shadowProtection = max(fighter._shadowProtection, protection);
    }
    _beginBurstTrace(
      protection > 0 ? LiteBurstKind.phase : LiteBurstKind.dash,
      duration,
      fighter: fighter,
    );
  }

  bool _copyEnemy(
    Point<double> from,
    Point<double> direction,
    LiteCoopFighter? fighter,
  ) {
    if ((fighter == null ? _mimic : fighter._mimic) != null) {
      message = 'La forma copiata dura finché viene abbattuta.';
      return false;
    }
    LiteEnemy? target;
    var best = double.infinity;
    for (final enemy in _attackableCreatures) {
      if (enemy.hp <= 0 ||
          enemy.kind.boss ||
          enemy.kind.echo ||
          isFloorMimic(enemy)) {
        continue;
      }
      final delta = enemy.position - from;
      final along = delta.x * direction.x + delta.y * direction.y;
      final across = (delta.x * direction.y - delta.y * direction.x).abs();
      if (along <= 0 ||
          along > 7 ||
          across > enemy.radius + .36 ||
          _lineBlocked(from, enemy.position))
        continue;
      if (along < best) {
        target = enemy;
        best = along;
      }
    }
    if (target == null) {
      message = 'Mira a un nemico a 7 m. Boss ed eco non sono copiabili.';
      return false;
    }
    final scale = difficulty.enemyStrength * (1 + .12 * max(0, stage - 1));
    final form = LiteMimicForm(
      target.kind,
      target.maxHp,
      fighter?.hp ?? hp,
      target._baseAttackDamage * scale,
    );
    if (fighter == null) {
      _mimic = form;
      hp = target.hp;
      shield = 0;
    } else {
      fighter._mimic = form;
      fighter.hp = target.hp;
      fighter.shield = 0;
    }
    achievements.add('predatore-speculare');
    message = 'Forma copiata · ${target.kind.label}.';
    if (target.kind == LiteEnemyKind.slime)
      _discoverPet(LiteCompanion.lumin, from);
    return true;
  }

  void _revertMimic(LiteMimicForm form, LiteCoopFighter? fighter) {
    if (fighter == null) {
      _mimic = null;
      hp = min(maxHp, form.originalHp * .65);
      _windup = 0;
    } else {
      fighter._mimic = null;
      fighter.hp = min(fighter.maxHp, form.originalHp * .65);
      fighter._windup = 0;
    }
    message = 'Forma distrutta · ritorni con il 65% della Vita che avevi.';
  }

  void _mimicStrike(
    LiteMimicForm? form,
    Point<double> from,
    Point<double> direction,
    int? owner, {
    double factor = 1,
    bool special = false,
    int? possessedBody,
  }) {
    final kind = form?.kind;
    final fighter = _coopFighterById(owner);
    final reachScale = special ? 1.0 : attributeAttackReach(fighter);
    final damage =
        (form?.damage ?? (owner == null ? 6 + (level - 1) * .8 : 6.0)) *
            factor +
        (special ? 0 : _attributeDamage(fighter));
    final wasHost = owner == null;
    final canHeal = wasHost && possessedBody == null;
    final attacker = owner ?? (possessedBody == null ? null : 0);
    if (kind == LiteEnemyKind.pustryth && special) {
      _putridWeb(
        from,
        direction,
        reach: 4.8,
        damage: damage,
        open: false,
        owner: attacker,
      );
      return;
    }
    if (kind == LiteEnemyKind.solrel) {
      _solrelVolley(
        from,
        direction,
        damage,
        shooter: attacker,
        fan: special ? 1 : 0,
      );
      return;
    }
    if (kind != null && _ranged(kind)) {
      final spread = kind == LiteEnemyKind.dronePostea
          ? [-.09, .09]
          : special
          ? [-.18, .0, .18]
          : [.0];
      for (final turn in spread) {
        projectiles.add(
          LiteProjectile(
            position: from,
            direction: _rotate(direction, turn),
            speed: kind == LiteEnemyKind.ragnoSaldatore ? 13 : 18,
            remaining: 10 * reachScale,
            damage: damage * (spread.length == 1 ? 1 : .65),
            kind: switch (kind) {
              LiteEnemyKind.ragnoSaldatore => LiteProjectileKind.plasma,
              LiteEnemyKind.dronePostea => LiteProjectileKind.pulse,
              LiteEnemyKind.granScostumato => LiteProjectileKind.cannon,
              _ => LiteProjectileKind.rifleBullet,
            },
            magic: kind == LiteEnemyKind.ragnoSaldatore,
            ownerCanHeal: canHeal,
            sourceCloneId: attacker,
          ),
        );
      }
      return;
    }
    if (kind == LiteEnemyKind.orbryx ||
        kind == LiteEnemyKind.rasvyr ||
        kind == LiteEnemyKind.miruscyrus) {
      final destination = _move(
        from,
        direction * (special ? 2.8 : 1.4),
        _playerRadius,
      );
      if (wasHost) {
        position = destination;
      } else {
        for (final fighter in coopFighters) {
          if (fighter.id == owner) fighter.position = destination;
        }
      }
      from = destination;
    }
    _melee(
      from,
      direction,
      LiteWeapon.guanti,
      damage,
      reach:
          reachScale *
          switch (kind) {
            LiteEnemyKind.rasvyr => 3.0,
            LiteEnemyKind.babyForestDemon || LiteEnemyKind.orbryx => 2.5,
            _ => special ? 3.2 : 1.75,
          },
      minDot: kind == LiteEnemyKind.slime ? .05 : .5,
      ownerCanHeal: canHeal,
      sourceCloneId: attacker,
      ignoredEnemyId: possessedBody,
    );
  }

  void _launchFireball(
    Point<double> from,
    Point<double> direction,
    double damage,
    int bounces,
    int? owner, {
    int burnChance = 0,
  }) {
    projectiles.add(
      LiteProjectile(
        position: from,
        direction: direction,
        speed: 14,
        remaining: 32,
        damage: damage,
        magic: true,
        kind: LiteProjectileKind.fireball,
        bounces: bounces,
        ignites: burnChance > 0 && _rng.nextInt(100) < burnChance,
        ownerCanHeal: owner == null,
        sourceCloneId: owner,
      ),
    );
  }

  void _launchSphere(
    Point<double> from,
    Point<double> direction,
    double damage,
    int? owner,
  ) {
    projectiles.add(
      LiteProjectile(
        position: from,
        direction: direction,
        speed: 12,
        remaining: 10.5,
        damage: damage,
        magic: true,
        kind: LiteProjectileKind.veyrthSphere,
        ownerCanHeal: owner == null,
        sourceCloneId: owner,
      ),
    );
  }

  void _fissure(
    Point<double> from,
    Point<double> direction,
    double range,
    double damage,
    int? owner,
  ) {
    var reach = 0.0;
    while (reach < range) {
      final length = min(range, reach + .2);
      final next = from + direction * length;
      if (_blocked(next, .14)) {
        for (final obstacle in obstacles) {
          if (obstacle.breakable && obstacle.visibleAt(next, .14)) {
            _breakObstacle(obstacle, damage, from);
            break;
          }
        }
        if (_blocked(next, .14)) break;
      }
      reach = length;
    }
    if (reach == 0) return;
    if (_combatImpacts.length >= 32) _combatImpacts.removeAt(0);
    _combatImpacts.add(
      LiteCombatImpact(
        LiteImpactTarget.fissure,
        _nextId++,
        from,
        time,
        end: from + direction * reach,
      ),
    );
    for (final enemy in enemies) {
      if (enemy.hp <= 0) continue;
      final delta = enemy.position - from;
      final along = delta.x * direction.x + delta.y * direction.y;
      final across = (delta.x * direction.y - delta.y * direction.x).abs();
      if (along < 0 ||
          along > reach ||
          across > .66 + enemy.radius ||
          _lineBlocked(from, enemy.position))
        continue;
      _hitEnemy(
        enemy,
        damage,
        ownerCanHeal: owner == null,
        sourceCloneId: owner,
        hitElement: _LiteHitElement.magic,
      );
    }
  }

  bool _raiseSkeletons(
    Point<double> source,
    Point<double> direction,
    int ownerId,
  ) {
    var raised = false;
    final flank = Point(-direction.y, direction.x) * 1.7;
    for (final (companion, side) in [
      (LiteCompanion.scheletroFalce, 1.0),
      (LiteCompanion.scheletroArco, -1.0),
    ]) {
      if (clones.any(
        (ally) =>
            ally.companion == companion &&
            ally.ownerId == ownerId &&
            ally.hp > 0,
      ))
        continue;
      clones.add(
        LiteClone(
          _safePoint(source + (flank + direction * 1.45) * side, .35, source),
          companion.life,
          companion.weapon,
          companion: companion,
          expiresAfter: 18,
          summoned: true,
          id: _nextId++,
          ownerId: ownerId,
        ),
      );
      raised = true;
    }
    return raised;
  }

  void _openBurst(
    Point<double> source,
    double radius,
    double damage,
    int ownerId, {
    double shock = 0,
    double push = 0,
    _LiteHitElement hitElement = _LiteHitElement.physical,
  }) {
    _tctBurst(source, radius, damage, ownerId, shock, push);
    for (final enemy in _attackableCreatures) {
      final hitPoint = enemy.closestHitboxPoint(source);
      final outside = enemy.burrow == null
          ? _distanceSquared(source, hitPoint) > radius * radius
          : !enemy.hitboxContains(source, extra: radius);
      if (_enemyIntangible(enemy) ||
          enemy.hp <= 0 ||
          outside ||
          _lineBlocked(source, hitPoint))
        continue;
      _hitEnemy(
        enemy,
        damage,
        ownerCanHeal: ownerId == 0,
        sourceCloneId: ownerId == 0 ? null : ownerId,
        hitElement: hitElement,
      );
      if (enemy.hp <= 0) continue;
      enemy.shockRemaining = max(enemy.shockRemaining, shock);
      if (push > 0) {
        enemy.position = _moveEnemyFromImpact(
          enemy,
          _unit(enemy.position - source) * push,
        );
      }
    }
  }

  bool _summonCompanions(
    LiteCompanion companion,
    int count,
    Point<double> source,
    Point<double> direction,
    int ownerId,
    int grade, {
    double damageMultiplier = 1,
  }) {
    final living = clones
        .where(
          (ally) =>
              ally.ownerId == ownerId &&
              ally.companion == companion &&
              ally.expiresAfter != null &&
              ally.hp > 0,
        )
        .length;
    final missing = count - living;
    if (companion != LiteCompanion.guardiaLunare &&
            companion != LiteCompanion.goblinColtello &&
            living > 0 ||
        missing <= 0)
      return false;
    final flank = Point(-direction.y, direction.x) * 1.3;
    for (var i = 0; i < missing; i++) {
      final beside =
          source + flank * ((i + living).isEven ? 1.0 : -1.0) + direction * .9;
      clones.add(
        LiteClone(
          _safePoint(beside, .35, source),
          companion.life * (1 + .25 * grade),
          companion.weapon,
          companion: companion,
          summoned: true,
          expiresAfter: granSummonDuration + (grade - 1) * 3,
          damageScale: (1 + .30 * grade) * damageMultiplier,
          id: _nextId++,
          ownerId: ownerId,
        ),
      );
    }
    return true;
  }

  double _duplicate(
    Point<double> source,
    Point<double> direction,
    LiteWeapon item,
    double life,
    double maximum, {
    int ownerId = 0,
  }) {
    final cost = (maximum * cloneFraction).ceilToDouble();
    final owned = clones.where(
      (clone) =>
          clone is! LiteCoopFighter &&
          clone.ownerId == ownerId &&
          clone.companion == null,
    );
    if (owned.length >= 3 ||
        owned.where((clone) => !clone.summoned).length >= 2 ||
        life - cost < 1) {
      return 0;
    }
    final beside = source + Point(-direction.y, direction.x) * 1.2;
    clones.add(
      LiteClone(
        _safePoint(beside, .35, source),
        cost,
        item,
        id: _nextId++,
        ownerId: ownerId,
      ),
    );
    return cost;
  }

  bool equipScroll(int slot, LiteScroll scroll) {
    if (finished || slot < 0 || slot >= equippedScrolls.length) return false;
    if (campaignQuickSlots && slot == quickScrollIndex()) {
      if (!_canEditQuickSlots(null)) return false;
      _quickLoadout.selectScroll(scroll);
      return true;
    }
    if (campaignQuickSlots && (hero != LiteHero.duplicatore || slot == 0)) {
      return false;
    }
    equippedScrolls[slot] = scroll;
    return true;
  }

  bool castScroll(
    int slot,
    Point<double> target, {
    bool useGrimoireSlot = false,
  }) {
    if (conditions.frozen ||
        hero == LiteHero.doppelganger ||
        !useGrimoireSlot &&
            (hero == LiteHero.slimeBlu || hero == LiteHero.reGoblin) &&
            slot == 0)
      return false;
    if (finished ||
        shopOpen ||
        blocking ||
        slot < 0 ||
        slot >= equippedScrolls.length ||
        _scrollCooldown > 0) {
      return false;
    }
    final scroll = useGrimoireSlot
        ? campaignQuickSlots && _quickLoadout.scrollSelected
              ? _quickLoadout.scroll
              : equippedScrolls[slot]
        : combatScrollAt(slot);
    if (scroll == null) return false;
    final usesArt = combatScrollUsesArt(slot, scroll);
    if (usesArt
        ? !learnedScrolls.contains(scroll)
        : scrolls[scroll.index] <= 0) {
      message = usesArt
          ? 'Impara prima questa Art usando una pergamena con Q.'
          : 'Qui serve una pergamena.';
      return false;
    }
    final companionSlotsFull =
        scroll == LiteScroll.richiamo && !_scrollSummonAvailable();
    if (oculum < scroll.cost || companionSlotsFull) {
      message = companionSlotsFull
          ? 'Non ci sono posti compagno liberi.'
          : 'Oculum insufficiente.';
      return false;
    }
    _openAssassinBox();
    lookAt(target);
    _scrollCooldown = .46;
    oculum -= scroll.cost;
    if (!usesArt) {
      scrolls[scroll.index]--;
      if (campaignQuickSlots &&
          !useGrimoireSlot &&
          slot == quickScrollIndex()) {
        _quickLoadout.selectScroll(scroll);
      }
      if (_rng.nextDouble() < (hero == LiteHero.duplicatore ? .70 : .35)) {
        learnedScrolls.add(scroll);
      }
    }
    final modifier =
        (weapon.moveset == LiteWeapon.scettro ? 1 + magicBonus : 1.0) *
        (1 + _power(LitePowerUp.prisma));
    _applyScrollEffect(scroll, aim, modifier);
    return true;
  }

  bool _scrollSummonAvailable([LiteCoopFighter? fighter]) =>
      clones
          .where(
            (clone) =>
                clone is! LiteCoopFighter &&
                clone.ownerId == (fighter?.id ?? 0),
          )
          .length <
      3;

  void _applyScrollEffect(
    LiteScroll scroll,
    Point<double> direction,
    double modifier, [
    LiteCoopFighter? fighter,
  ]) {
    final origin = fighter?.position ?? position;
    final owner = fighter?.id;
    switch (scroll) {
      case LiteScroll.dardo:
      case LiteScroll.raggioAlPlasma:
        final plasma = scroll == LiteScroll.raggioAlPlasma;
        projectiles.add(
          LiteProjectile(
            position: origin,
            direction: direction,
            speed: plasma ? 45 : 17,
            remaining: plasma ? 10 : 12,
            damage: (plasma ? 22 : 24) * modifier,
            magic: true,
            kind: plasma
                ? LiteProjectileKind.plasma
                : LiteProjectileKind.normal,
            ownerCanHeal: owner == null,
            sourceCloneId: owner,
          ),
        );
      case LiteScroll.onda:
        for (final enemy in _attackableCreatures) {
          if (enemy.hp > 0 &&
              _distanceSquared(origin, enemy.position) <=
                  _square(4.3 + enemy.radius) &&
              !_lineBlocked(origin, enemy.position)) {
            if (_enemyIntangibility(enemy) case final reason?) {
              _recordIntangible(enemy, reason);
              continue;
            }
            _hitEnemy(
              enemy,
              19 * modifier,
              ownerCanHeal: owner == null,
              sourceCloneId: owner,
              impactFrom: fighter?.position,
              hitElement: _LiteHitElement.magic,
            );
            enemy.position = _moveEnemyFromImpact(
              enemy,
              _unit(enemy.position - origin) * 1.3,
            );
          }
        }
      case LiteScroll.velo:
        if (fighter == null) {
          shield = max(shield, 15);
        } else {
          fighter.shield = max(fighter.shield, 15);
        }
      case LiteScroll.richiamo:
        clones.add(
          LiteClone(
            _safePoint(origin - direction * 1.2, .35, origin),
            9,
            LiteWeapon.spadaScudo,
            summoned: true,
            id: _nextId++,
            ownerId: owner ?? 0,
          ),
        );
      case LiteScroll.braceErrante:
        _launchFireball(origin, direction, 22 * modifier, 3, owner);
      case LiteScroll.spaccaterra:
        _fissure(origin, direction, 7.8, 29 * modifier, owner);
      case LiteScroll.falciLunari:
        _lunarVolley(origin, direction, 14 * modifier, owner: owner);
      case LiteScroll.linfaVerde:
        _healFighter((fighter?.maxHp ?? maxHp) * .20, fighter);
        (fighter?._block ?? _block).recover(fighter?.weapon ?? weapon);
    }
  }

  void _enemyTick(LiteEnemy enemy, double elapsed, {double? reactionSeconds}) {
    if (enemy.mirror case final mirror?) {
      mirror.intangible = max(0, mirror.intangible - elapsed);
    }
    if (_tickCoopImpostor(enemy, elapsed)) return;
    if (enemy.tacticallyDashing && _tickEnemyTacticalDash(enemy, elapsed))
      return;
    if (enemy._openQueued != null && _tickQueuedEnemyOpen(enemy, elapsed))
      return;
    if (inSecretAct &&
        enemy.clashRemaining <= 0 &&
        _tickSecretBoss(enemy, elapsed)) {
      return;
    }
    enemy.hitFlash = max(0, enemy.hitFlash - elapsed);
    if (enemy.kind == LiteEnemyKind.veyrth) {
      _tickVeyrthSummons(enemy, elapsed);
    }
    // Let the clash retreat finish before a monster's own AI takes over.
    if (enemy.clashRemaining > 0) {
      final slice = min(elapsed, enemy.clashRemaining);
      enemy.position = _move(
        enemy.position,
        enemy.clashDirection * (slice * 10.5),
        enemy.radius,
      );
      enemy.clashRemaining = max(0, enemy.clashRemaining - elapsed);
      _recordBurstTrace(-enemy.id, enemy.position, enemy.clashRemaining);
      return;
    }
    if (isFloorMimic(enemy)) {
      _tickFloorMimic(enemy, elapsed);
      return;
    }
    if (enemy.kind == LiteEnemyKind.scienziatoPazzo) {
      _tickPosteaScientist(enemy, elapsed, reactionSeconds ?? elapsed);
      return;
    }
    if (_shadowRays.containsKey((true, enemy.id))) return;
    if (_tickPosteaGuard(enemy, elapsed)) return;
    if (enemy.errato != null && enemy.stunned <= 0) {
      _tickHostileErrato(enemy, elapsed);
      return;
    }
    if (enemy._banditWarden && enemy.stunned <= 0) {
      _tickBanditWarden(enemy, elapsed);
      return;
    }
    if (enemy.kind == LiteEnemyKind.baghest && enemy.stunned <= 0) {
      _baghestTick(enemy, elapsed);
      return;
    }
    if (enemy.burrow != null) {
      _tickBurrow(enemy, elapsed);
      return;
    }
    if (enemy.stunned > 0) {
      enemy.chamberWarning = null;
      enemy.stunned = max(0, enemy.stunned - elapsed);
      enemy.windup = 0;
      return;
    }
    if (enemy.kind == LiteEnemyKind.cuccioloDivoramitu) {
      final heading = _unit(_enemyAimFrom(enemy.position) - enemy.position);
      enemy.position = _chooseLane(
        enemy.position,
        heading,
        elapsed * enemy.kind.speed,
        enemy.radius,
        rightFirst: enemy.id.isEven,
      );
      return;
    }
    if (enemy.muddied > 0) {
      enemy.muddied = max(0, enemy.muddied - elapsed);
      final phase = (enemy.muddied * 6).floor();
      final angle =
          _LiteRandom(seed ^ enemy.id * 20011 ^ phase * 189657).nextDouble() *
          2 *
          pi;
      enemy.position = _move(
        enemy.position,
        Point(cos(angle), sin(angle)) * (elapsed * enemy.kind.speed * .82),
        enemy.radius,
      );
      enemy.windup = 0;
      return;
    }
    if (_tickAnnexArenaEnemy(enemy, elapsed)) return;
    if ((inSecretAct || isFloorWingEnemy(enemy)) &&
        _tickSecretRoster(enemy, elapsed))
      return;
    if (enemy.kind == LiteEnemyKind.bunnys) {
      _tickBunnys(enemy, elapsed);
      return;
    }
    if (enemy.fiveFlames) _tickFiveFlames(enemy, elapsed);
    if (_tickMiddleRealmEnemy(enemy, elapsed)) return;
    if (_tickChamber(enemy, elapsed) && enemy.kind != LiteEnemyKind.veyrth) {
      return;
    }
    if (enemy.kind == LiteEnemyKind.reGoblin)
      this._goblinSummons(enemy, elapsed);
    if (this._answerSlime(enemy, elapsed)) return;
    if (enemy.kind == LiteEnemyKind.veyrth) {
      _tickVeyrth(enemy, elapsed);
      return;
    }
    if (enemy.kind == LiteEnemyKind.arconte) {
      _tickArchon(enemy, elapsed);
      return;
    }
    if (enemy.kind == LiteEnemyKind.megaPolloBionico) {
      _tickMegaPollo(enemy, elapsed);
      return;
    }
    if (_tickThirdEnemy(enemy, elapsed)) return;
    if (enemy.mirror != null) {
      _tickMirror(enemy, elapsed);
      return;
    }
    final ranged = _ranged(enemy.kind);
    if (enemy.windup > 0) {
      if (enemy.guard != null && !_guardCanCompleteAttack(enemy)) {
        enemy.windup = 0;
        enemy.attackTarget = null;
        enemy.cooldown = max(enemy.cooldown, .15);
        return;
      }
      final target = enemy.attackTarget;
      if (enemy.windup <= .19 &&
          _hasAttackLunge(enemy.kind) &&
          target != null) {
        final advance = min(
          18.3 * elapsed,
          max(0.0, target.distanceTo(enemy.position) - .62),
        );
        final direction = _unit(target - enemy.position);
        enemy.position = _move(
          enemy.position,
          direction * advance,
          enemy.radius,
        );
      }
      enemy.windup = max(0, enemy.windup - elapsed);
      if (enemy.windup == 0) {
        _resolveEnemyAttack(enemy, ranged);
        if (enemy.clashRemaining <= 0) enemy._strikePose = .24;
      }
      return;
    }
    final pressure = _floorCyclePressure(enemy);
    final recovery =
        (1 + pressure * .22) *
        (_enemyNativeOpen(enemy) != null
            ? _enemySkillRecovery(
                enemy,
                enemy.profile?.role ?? LiteEnemyProfile._roleFor(enemy.kind),
              )
            : enemy.profile?.recoveryRate ?? 1);
    enemy.cooldown = max(0, enemy.cooldown - elapsed * recovery);
    final kind = enemy.kind;
    final cannon = kind == LiteEnemyKind.granScostumato;
    final target = enemy.guard != null
        ? _encounterTarget(enemy, elapsed)
        : _enemyAimFrom(enemy.position, ignoreBreakable: cannon);
    if (target == null || target == enemy.position) {
      enemy.attackTarget = null;
      return;
    }
    final distance = _distance(target, enemy.position);
    enemy.attackTarget = target;
    final baseReach = switch (kind) {
      LiteEnemyKind.granScostumato => 10.5,
      LiteEnemyKind.ragnoSaldatore => 8.6,
      LiteEnemyKind.dronePostea => 6.4,
      LiteEnemyKind.scostubandito => 7.5,
      LiteEnemyKind.miruscyrus => 4.6,
      LiteEnemyKind.rasvyr => 3.25,
      LiteEnemyKind.orbryx => 3.8,
      LiteEnemyKind.lupoLunare => 4.2,
      LiteEnemyKind.goblinFango || LiteEnemyKind.goblinColla => 7.2,
      LiteEnemyKind.goblinColtello => 4.2,
      LiteEnemyKind.reGoblin => 2.8,
      LiteEnemyKind.moscaCampana => 3.25,
      LiteEnemyKind.solrel => 8.8,
      LiteEnemyKind.armadilloCorazzato => 4.5,
      LiteEnemyKind.pustryth => 4.8,
      LiteEnemyKind.patalpa => LitePatalpaCombat.shovelReach,
      LiteEnemyKind.guardianoSolare => enemy.combatCycle % 3 == 2 ? 3.4 : 12,
      LiteEnemyKind.eliteSolare => 7.4,
      LiteEnemyKind.custodeLunare => 3.35,
      LiteEnemyKind.diavolo => 10.2,
      LiteEnemyKind.demoneMinore => 3.5,
      LiteEnemyKind.demoneIntermedio || LiteEnemyKind.demoneMaggiore => 3.1,

      _ => 1.15 + enemy.radius,
    };
    final ideal = baseReach * (enemy.profile?.reachScale ?? 1);
    if (_tryEnemyTacticalDash(enemy, target, ideal.toDouble())) return;
    final canWindUp = enemy.cooldown <= 0 && distance < ideal;
    final needsApproach = distance > ideal * .84;
    final lineBlocked =
        (canWindUp || !needsApproach) &&
        _lineBlocked(enemy.position, target, ignoreBreakable: cannon);
    if (canWindUp && !lineBlocked) {
      if (_enemyNativeOpen(enemy) case final open?
          when _beginEnemyOpen(enemy, open, target)) {
        return;
      }
      enemy.windup = _basicEnemyWindup(kind);
      if (kind == LiteEnemyKind.sacrycrab) enemy._prepareSacrycrabMove();
      return;
    }
    final learnedMelee = _learnedCombatStyle(enemy, LiteObservedTactic.melee);
    final needsSpace =
        ranged &&
        kind != LiteEnemyKind.guardianoSolare &&
        distance < 3.1 + min(1.3, learnedMelee * .35);
    final strafe =
        ranged && !needsApproach && !needsSpace && enemy.cooldown > .35;
    if (needsApproach || lineBlocked || needsSpace || strafe) {
      final dx = target.x - enemy.position.x;
      final dy = target.y - enemy.position.y;
      final scale = distance <= 1e-9 ? 0.0 : (needsSpace ? -1 : 1) / distance;
      final forward = Point(dx * scale, dy * scale);
      final flank =
          Point(-forward.y, forward.x) * (enemy.id.isEven ? 1.0 : -1.0);
      final learnedRanged = _learnedCombatStyle(
        enemy,
        LiteObservedTactic.ranged,
      );
      final direction = strafe
          ? flank
          : !ranged && distance > 3.1 && !lineBlocked
          ? _unit(forward + flank * (.28 + min(.48, learnedRanged * .15)))
          : forward;
      final speed =
          enemy.kind.speed *
          (1 + pressure * .12) *
          (strafe ? .48 : 1) *
          (strafe || needsSpace ? recovery : 1) *
          this.terrainSpeedAt(enemy.position, enemy: true) *
          elapsed *
          (arenaTrial == LiteArenaTrial.caccia ? 1.15 : 1) *
          (enemy.hitFlash > 0 || enemy.shockRemaining > 0 ? .70 : 1);
      if (enemy.guard case final mind?
          when !strafe &&
              !needsSpace &&
              (learnedRanged == 0 ||
                  ranged ||
                  lineBlocked ||
                  distance <= 3.1)) {
        _followBelief(enemy, mind, target, elapsed, travel: speed);
      } else {
        enemy.position = _chooseLane(
          enemy.position,
          direction,
          speed,
          enemy.radius,
          rightFirst: enemy.id.isEven,
        );
      }
    }
  }

  String get bossStatus {
    final mega = enemies
        .where(
          (enemy) =>
              enemy.hp > 0 && enemy.kind == LiteEnemyKind.megaPolloBionico,
        )
        .firstOrNull;
    final megaStatus = mega == null
        ? ''
        : ' · ${mega.kind.label} ${mega.megaPolloPhase}/2'
              '${mega.megaPolloCue?.label == null ? '' : ' · ${mega.megaPolloCue!.label}'}';
    final stormBoss = enemies
        .where((enemy) => enemy.kind == LiteEnemyKind.aerovyr && enemy.hp > 0)
        .firstOrNull;
    final stormStatus = stormBoss == null
        ? ''
        : ' · Aerovyr ${aerovyrPhase(stormBoss)}/3';
    if (bossRushActive) {
      final next = bossRushSecondsToNext;
      return ' · Boss Rush $bossRushDeployed/$bossRushRosterSize'
          '${next == null ? '' : ' · prossimo tra $next s'}$megaStatus$stormStatus';
    }
    if (mega != null) return megaStatus;
    final scientist = enemies
        .where(
          (enemy) =>
              enemy.hp > 0 && enemy.kind == LiteEnemyKind.scienziatoPazzo,
        )
        .firstOrNull;
    if (scientist != null) {
      final cue = scientist.scientistCue;
      if (scientist.scientistHealRemaining > 0) {
        return ' · ${scientist.kind.label} · Rigenerazione';
      }
      return ' · ${scientist.kind.label}${cue == null ? '' : ' · ${cue.attack.label}'}';
    }
    if (inSecretAct) return secretBossStatus;
    final boss = enemies
        .where((enemy) => enemy.kind == LiteEnemyKind.arconte && enemy.hp > 0)
        .firstOrNull;
    if (boss != null) {
      final attack = boss.attacking ? boss.archonAttack : null;
      return ' · Arconte ${boss.archonPhase}/2'
          '${attack == null ? '' : ' · ${attack.label}'}';
    }
    if (stormBoss != null) return stormStatus;
    return switch (finalBossPhase) {
      LiteFinalBossPhase.inactive || LiteFinalBossPhase.defeated => '',
      LiteFinalBossPhase.tangible => ' · Veyrth vulnerabile',
      LiteFinalBossPhase.intangible => ' · Distruggi gli echi',
      LiteFinalBossPhase.beamTangible => ' · Raggio attivo',
      LiteFinalBossPhase.beamIntangible => ' · Raggio ed echi attivi',
    };
  }

  (Point<double>, Point<double>)? archonFault(LiteEnemy boss) {
    final mark = boss.attackTarget;
    if (mark == null) return null;
    final heading = _unit(mark - boss.position);
    if (heading.magnitude <= 1e-9) return null;
    var distance = _boundBeam(boss.position, heading);
    for (final wall in obstacles) {
      distance = min(
        distance,
        _beamCoverDistance(boss.position, heading, wall, distance),
      );
    }
    return (boss.position, boss.position + heading * distance);
  }

  Iterable<Point<double>> archonCrownDirections(LiteEnemy boss) sync* {
    final to = (boss.attackTarget ?? position) - boss.position;
    final angle = atan2(to.y, to.x);
    // Leave a gap in the direction of the marked target.
    for (var i = 1; i < 12; i++) {
      final heading = angle + i * pi / 6;
      yield Point(cos(heading), sin(heading));
    }
  }

  void _tickArchon(LiteEnemy boss, double elapsed) {
    const patterns = [
      [LiteArchonAttack.impact, LiteArchonAttack.fault],
      [LiteArchonAttack.fault, LiteArchonAttack.crown, LiteArchonAttack.impact],
    ];
    final phase = boss.archonPhase;
    _checkArchonBreach(boss);
    if (boss.windup > 0) {
      boss.windup = max(0, boss.windup - elapsed);
      if (boss.windup > 0) return;
      final attack = boss.archonAttack;
      if (attack != null) _resolveArchonAttack(boss, attack);
      final recovery = phase == 1 ? 1.65 : 1.14;
      boss.cooldown = attack == null
          ? recovery
          : difficulty._attackRecovery(recovery, attack.windup);
      boss.archonAttack = null;
      return;
    }
    boss.cooldown = max(0, boss.cooldown - elapsed);
    if (boss.cooldown > 0) return;
    final pattern = patterns[phase - 1];
    final attack = pattern[boss.combatCycle++ % pattern.length];
    final target = _enemyAimFrom(boss.position);
    boss.attackTarget = target == boss.position
        ? target + const Point<double>(-1, 0)
        : target;
    boss.archonAttack = attack;
    boss.windup = attack.windup;
  }

  void _checkArchonBreach(LiteEnemy boss) {
    if (boss.archonPhase != 2 || _rushBossFor(boss) != null) return;
    final quest = quests
        .where((item) => item.id == 'p$stage:breccia')
        .firstOrNull;
    if (quest != null) _advanceMission(quest);
  }

  void _resolveArchonAttack(
    LiteEnemy boss,
    LiteArchonAttack attack, {
    int? ghostActor,
    double? allyDamage,
  }) {
    boss._strikePose = .24;
    final baseDamage = attack.damage * boss.liveryPower;
    final damage = allyDamage ?? (ghostActor != null
        ? baseDamage
        : baseDamage *
              difficulty.enemyStrength *
              difficulty._enemyAttackPower *
              _challengeDamageScale(boss.kind, source: boss));
    if (attack == LiteArchonAttack.crown) {
      for (final heading in archonCrownDirections(boss)) {
        if (ghostActor != null) {
          projectiles.add(_ghostBodyProjectile(
            boss, heading, ghostActor, LiteProjectileKind.veyrthSphere,
            damage, speed: 8.4, range: 28, magic: true,
          ));
          continue;
        }
        projectiles.add(
          LiteProjectile(
            position: boss.position,
            direction: heading,
            speed: 8.4,
            remaining: 28,
            damage: damage,
            fromEnemy: true,
            hostileSourceId: boss.id,
            magic: true,
            kind: LiteProjectileKind.veyrthSphere,
          ),
        );
      }
      return;
    }
    final mark = boss.attackTarget;
    if (mark == null) return;
    final lane = attack == LiteArchonAttack.fault ? archonFault(boss) : null;
    if (attack == LiteArchonAttack.fault && lane == null) return;
    if (lane == null) {
      _recordImpact(LiteImpactTarget.verdict, boss.id, mark);
    } else {
      if (_combatImpacts.length >= 32) _combatImpacts.removeAt(0);
      _combatImpacts.add(
        LiteCombatImpact(
          LiteImpactTarget.fissure,
          _nextId++,
          lane.$1,
          time,
          end: lane.$2,
        ),
      );
    }
    bool hits(Point<double> at, double radius) {
      if (lane == null) return _distance(at, mark) <= attack.radius + radius;
      final axis = _unit(lane.$2 - lane.$1);
      final offset = at - lane.$1;
      final along = offset.x * axis.x + offset.y * axis.y;
      final across = (offset.x * axis.y - offset.y * axis.x).abs();
      return along >= 0 &&
          along <= _distance(lane.$1, lane.$2) &&
          across <= attack.radius + radius &&
          !_lineBlocked(lane.$1, at);
    }

    if (ghostActor != null) {
      if (lane == null && _lineBlocked(boss.position, mark)) return;
      for (final foe in _ghostBodyFoes.toList(growable: false)) {
        final origin = lane?.$1 ?? mark;
        final point = foe.closestHitboxPoint(origin);
        if (hits(point, foe.hitboxRadius) && !_lineBlocked(origin, point)) {
          _ghostBodyHit(foe, damage, origin, ghostActor, magic: true);
        }
      }
      return;
    }

    if ((!hostDown || isGhost()) && hits(position, _playerRadius)) {
      _damagePlayer(damage, hostileSourceId: boss.id);
    }
    for (final ally in _damageableAllies) {
      if ((ally.hp > 0 || ally is LiteCoopFighter && isGhost(ally)) &&
          hits(ally.position, .42)) {
        _hitAlly(ally, damage, hostileSourceId: boss.id);
      }
    }
  }

  void _recoverStrandedVeyrthEchoes({bool checkAccess = false}) {
    bool grounded(Point<double> at, double radius) =>
        at.x.isFinite && at.y.isFinite &&
        !_blocked(at, radius) && !inExplorationAtrium(at);
    final echoes = enemies.where((enemy) =>
        enemy.kind == LiteEnemyKind.minionVeyrth && enemy.hp > 0);
    if (echoes.isEmpty) return;
    final boss = enemies.where((enemy) =>
        enemy.kind == LiteEnemyKind.veyrth && enemy.hp > 0).firstOrNull;
    if (boss == null) return;
    for (final echo in echoes) {
      final onGround = grounded(echo.position, echo.radius);
      if (onGround && !checkAccess) continue;
      final fighters = [
        if (canActAsFighter() && grounded(position, echo.radius)) position,
        for (final guest in coopFighters)
          if (guest.connected && canActAsFighter(guest) &&
              grounded(guest.position, echo.radius)) guest.position,
      ];
      final anchors = [boss.position, chamberCenter, ...fighters];
      final access = fighters.isEmpty
          ? anchors.where((at) => grounded(at, echo.radius)).toList()
          : fighters;
      if (onGround && _veyrthEchoHasPath(echo.position, echo.radius, access)) {
        continue;
      }
      for (final anchor in [...anchors, position]) {
        if (!grounded(anchor, echo.radius)) continue;
        final preferred = anchor + const Point<double>(0, 1.6);
        final landing = grounded(preferred, echo.radius) &&
                !_lineBlocked(anchor, preferred)
            ? preferred
            : anchor;
        if (checkAccess && !_veyrthEchoHasPath(landing, echo.radius, access)) {
          continue;
        }
        echo.position = landing;
        break;
      }
    }
  }

  bool _veyrthEchoHasPath(
    Point<double> origin,
    double radius,
    List<Point<double>> anchors,
  ) {
    if (anchors.isEmpty) return false;
    bool openLine(Point<double> a, Point<double> b) => !_lineBlocked(
      a, b, radius: radius, ignoreBreakable: true, ignoreAmphorae: true,
    );
    if (anchors.any((anchor) => openLine(origin, anchor))) return true;

    // Only check grounded echoes at load and at the boss's summon interval.
    // Walk round ordinary cover: lack of direct sight is not a softlock.
    const spacing = .42;
    final columns = (width / spacing).ceil() + 2;
    final rows = (height / spacing).ceil() + 2;
    final x0 = origin.x % spacing;
    final y0 = origin.y % spacing;
    final first = ((origin.y - y0) / spacing).round() * columns +
        ((origin.x - x0) / spacing).round();
    final visited = List<bool>.filled(rows * columns, false)..[first] = true;
    final pending = Queue<int>()..add(first);
    while (pending.isNotEmpty) {
      final index = pending.removeFirst();
      final x = index % columns;
      final y = index ~/ columns;
      final at = Point(x0 + x * spacing, y0 + y * spacing);
      if (anchors.any((anchor) =>
          at.distanceTo(anchor) <= spacing * 1.5 && openLine(at, anchor))) {
        return true;
      }
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final nx = x + dx, ny = y + dy;
        if (nx < 0 || nx >= columns || ny < 0 || ny >= rows) continue;
        final nextIndex = ny * columns + nx;
        if (visited[nextIndex]) continue;
        final next = Point(x0 + nx * spacing, y0 + ny * spacing);
        if (_blockedAt(next.x, next.y, radius,
                ignoreBreakable: true, ignoreAmphorae: true) ||
            !openLine(at, next)) {
          continue;
        }
        visited[nextIndex] = true;
        pending.add(nextIndex);
      }
    }
    return false;
  }

  void _tickVeyrthSummons(LiteEnemy boss, double elapsed) {
    boss.summonIn -= elapsed;
    if (boss.summonIn <= 1e-9) {
      boss.summonIn += finalSummonInterval;
      final angle = _rng.nextDouble() * 2 * pi;
      final near = boss.position + Point(cos(angle), sin(angle)) * 2.0;
      _spawnEnemy(LiteEnemyKind.minionVeyrth, near, summonedBy: boss);
      _recoverStrandedVeyrthEchoes(checkAccess: true);
    }
  }

  void _tickVeyrth(LiteEnemy boss, double elapsed) {
    boss.beamReadyIn = max(0, boss.beamReadyIn - elapsed);
    if (_activeBeam != null) return;
    if (boss.windup > 0) {
      if (boss.preparingBeam) {
        boss.attackTarget ??= _enemyAimFrom(boss.position);
      }
      boss.windup = max(0, boss.windup - elapsed);
      if (boss.windup > 1e-9) return;
      boss.windup = 0;
      if (boss.preparingBeam) {
        boss.preparingBeam = false;
        if (!finalBossTangible) {
          boss.windup = finalSphereWindup;
          return;
        }
        _activeBeam = LiteBeam(
          boss.position,
          _veyrthBeamHeading(boss),
          casterId: boss.id,
        );
        boss.beamReadyIn = 11.5;
        message = 'Veyrth ha scatenato il raggio. Cerca un riparo.';
      } else {
        _fireVeyrthSpheres(boss);
      }
      boss._strikePose = .24;
      boss.cooldown = 1.35;
      return;
    }
    boss.cooldown = max(0, boss.cooldown - elapsed);
    if (boss.cooldown > 0) return;
    boss.preparingBeam = boss.beamReadyIn <= 0 && finalBossTangible;
    boss.attackTarget = _enemyAimFrom(boss.position);
    boss.windup = boss.preparingBeam ? .75 : finalSphereWindup;
  }

  void _tickMirror(LiteEnemy boss, double elapsed) {
    final build = boss.mirror!;
    final skillTime = elapsed * _mirrorSkillPace;
    build.signatureCooldown = max(0, build.signatureCooldown - skillTime);
    build.techniqueCooldown = max(0, build.techniqueCooldown - skillTime);
    build.openCooldown = max(0, build.openCooldown - skillTime);
    build.formRemaining = max(0, build.formRemaining - elapsed);
    build.talentCooldown = max(0, build.talentCooldown - skillTime);
    build.artCooldown = max(0, build.artCooldown - skillTime);
    build.secondaryArtCooldown = max(0, build.secondaryArtCooldown - skillTime);
    final recovery =
        build.power(LitePowerUp.condotto) +
        (build.chosenArt == null ? 0 : .16 + .35 * difficulty.index);
    final copied = _coopFighterById(build.playerId);
    final capacity = copied?.maxOculum ?? maxOculum;
    if (recovery > 0 && build.oculum < capacity) {
      build.oculum = min(capacity, build.oculum + recovery * elapsed);
    }
    if (boss.windup > 0) {
      boss.windup = max(0, boss.windup - elapsed);
      if (boss.windup > 1e-9) return;
      boss.windup = 0;
      if (build.chargingVerdict) {
        build.chargingVerdict = false;
        final mark = boss.attackTarget;
        if (mark != null) _resolveVerdict(boss, mark);
        return;
      }
      _fireMirrorWeapon(
        boss,
        _unit((boss.attackTarget ?? position) - boss.position),
      );
      boss._strikePose = .24;
      return;
    }
    boss.cooldown = max(0, boss.cooldown - elapsed);
    final target =
        copied != null &&
            copied.connected &&
            copied.hp > 0 &&
            !_boxHiddenFrom(copied.id, boss.id) &&
            !_assassinVeiled
        ? copied.position
        : _enemyAimFrom(boss.position);
    boss.attackTarget = target;
    final delta = target - boss.position;
    final distance = delta.magnitude;
    final direction = _unit(delta);
    final ranged = _usesRangedWeapon(boss);
    final isLight = boss.kind == LiteEnemyKind.luce;
    final hasLine = !_lineBlocked(boss.position, target);
    if (!isCoopImpostor(boss) &&
        build.signatureCooldown <= 0 &&
        distance <= 10.5) {
      if (boss.kind == LiteEnemyKind.ombra &&
          (_mirrorThreatened(boss) || distance < 6.1)) {
        _shadowStep(boss, target, direction);
        return;
      }
      if (isLight && hasLine) {
        build.signatureCooldown = 6.8;
        build.chargingVerdict = true;
        boss.windup = .76;
        boss.cooldown = .65;
        return;
      }
    }
    if (!boss.kind.echo && build.talentCooldown <= 0 && hasLine) {
      if (build.hero == LiteHero.evasore && _mirrorThreatened(boss)) {
        build.intangible = .21;
        build.talentCooldown = isLight ? 3.2 : 4.2;
        final side = Point(-direction.y, direction.x) * (isLight ? 1.4 : -1.4);
        boss.position = _move(boss.position, side, boss.radius);
        return;
      }
      if (build.hero == LiteHero.duplicatore &&
          distance < (isLight ? 6.5 : 10.0) &&
          _summonMirrorEcho(boss)) {
        build.talentCooldown = isLight ? 5.2 : 4.25;
        return;
      }
      if (_mirrorExtraTalent(boss, direction, distance)) return;
    }
    if (!boss.kind.echo && hasLine) {
      if (build.artCooldown <= 0 &&
          _castMirrorLearnedArt(boss, direction, distance)) {
        return;
      }
      if (build.secondaryArtCooldown <= 0 &&
          _castMirrorLearnedArt(boss, direction, distance, secondary: true)) {
        return;
      }
      if (build.artCooldown <= 0 &&
          _castMirrorScroll(boss, direction, distance)) {
        return;
      }
    }
    if (!boss.kind.echo &&
        hasLine &&
        boss.cooldown <= 0 &&
        _tryMirrorOpenWarning(boss, target)) {
      return;
    }
    if (!boss.kind.echo &&
        hasLine &&
        boss.cooldown <= 0 &&
        _tryMirrorTechnique(boss, direction, distance)) {
      boss.cooldown = .45;
      return;
    }
    final reach = build.weapon.range * (isLight && ranged ? .88 : .76);
    if (boss.cooldown <= 0 && distance <= reach && hasLine) {
      boss.windup = switch (build.weapon.moveset) {
        LiteWeapon.carabinaImpulsi => .43,
        LiteWeapon.piccaOssidiana => .20,
        LiteWeapon.balestraRunica => .29,
        LiteWeapon.guanti => .32,
        _ => isLight ? .28 : .17,
      };
      boss.cooldown = build.weapon.cooldown + (isLight ? .45 : .3);
      return;
    }
    final retreats = isLight && ranged && distance < reach * .55;
    if (!retreats && hasLine && distance <= reach * .85) return;
    final stride =
        boss.kind.speed *
        elapsed *
        (1 + build.power(LitePowerUp.passo)) *
        (boss.shockRemaining > 0 ? .70 : 1) *
        (retreats ? -.70 : 1.0);
    final next = _move(boss.position, direction * stride, boss.radius);
    if (next != boss.position) {
      boss.position = next;
    } else {
      final side =
          Point(-direction.y, direction.x) *
          (stride * (boss.id.isEven ? -1 : 1));
      boss.position = _move(boss.position, side, boss.radius);
    }
  }

  void _shadowStep(LiteEnemy boss, Point<double> target, Point<double> toward) {
    final build = boss.mirror!;
    final side = Point(-toward.y, toward.x);
    final firstSide = build.actionCycle.isEven ? side : side * -1.0;
    for (final offset in [
      firstSide * 3.8 - toward * 1.35,
      firstSide * -3.8 - toward * 1.35,
      toward * 3.7,
    ]) {
      final candidate = target + offset;
      if (_blocked(candidate, boss.radius)) continue;
      boss.position = candidate;
      break;
    }
    build.signatureCooldown = 9.0;
    build.shadowVeilRemaining = shadowVeilDuration;
    boss.cooldown = .57;
    message = 'La tua Ombra attraversa il Velo · Intangibile per 3 s.';
  }

  void _resolveVerdict(LiteEnemy boss, Point<double> mark) {
    boss._strikePose = .24;
    _recordImpact(LiteImpactTarget.verdict, boss.id, mark);
    final damage =
        verdictDamage *
        (1 + boss.mirror!.power(LitePowerUp.prisma)) *
        _challengeDamageScale(boss.kind, source: boss);
    if (_distanceSquared(position, mark) <= _square(verdictRadius) &&
        !_lineBlocked(boss.position, position)) {
      _damagePlayer(damage, hostileSourceId: boss.id);
    }
    for (final clone in _damageableAllies) {
      if (_distanceSquared(clone.position, mark) <= _square(verdictRadius) &&
          !_lineBlocked(boss.position, clone.position)) {
        _hitAlly(clone, damage, hostileSourceId: boss.id);
      }
    }
  }

  bool _mirrorThreatened(LiteEnemy boss) {
    if (_distanceSquared(position, boss.position) <= 2.1 * 2.1 &&
        _attackCooldown > .04) {
      return true;
    }
    for (final shot in projectiles) {
      if (shot.fromEnemy || shot.remaining <= 0) continue;
      if (_distanceSquared(shot.position, boss.position) <= 3 * 3) return true;
    }
    return false;
  }

  bool _summonMirrorEcho(
    LiteEnemy boss, {
    bool summoned = false,
    bool usingOpen = false,
    LiteHero? echoHero,
    LiteWeapon? echoWeapon,
  }) {
    final build = boss.mirror!;
    var duplicates = 0;
    var summons = 0;
    for (final other in enemies) {
      if (other.kind != LiteEnemyKind.ecoSpeculare ||
          other.hp <= 0 ||
          other.mirror?.playerId != build.playerId)
        continue;
      if (other.mirrorSummon) {
        summons++;
      } else {
        duplicates++;
      }
    }
    if (summoned ? summons >= (usingOpen ? 2 : 1) : duplicates >= 2)
      return false;
    final cost = (boss.maxHp * cloneFraction).ceilToDouble();
    if (!usingOpen && !summoned && boss.hp - cost < 1) return false;
    if (!usingOpen && !summoned) boss.hp -= cost;
    final direction = _unit(position - boss.position);
    final beside =
        Point(-direction.y, direction.x) * (duplicates.isEven ? 1.3 : -1.3);
    final echo = _spawnEnemy(
      LiteEnemyKind.ecoSpeculare,
      boss.position + beside,
      summonedBy: boss,
      maxHealth: usingOpen
          ? 22 + LiteRun.openGradeFor(build.sourceLevel) * 7.0
          : summoned
          ? 9
          : cost,
    );
    echo.mirrorSummon = summoned;
    echo.mirror = LiteMirrorBuild(
      hero: echoHero ?? build.hero,
      weapon: echoWeapon ?? (summoned ? LiteWeapon.spadaScudo : build.weapon),
      playerId: build.playerId,
      slots: [],
      quantities: [],
      learned: {},
      oculum: 0,
      damage: summoned ? 8 : build.damage,
      shield: 0,
    );
    return true;
  }

  bool _castMirrorScroll(
    LiteEnemy boss,
    Point<double> direction,
    double distance,
  ) {
    final build = boss.mirror!;
    final count = build.slots.length;
    for (var offset = 0; offset < count; offset++) {
      final slot = (build.actionCycle + offset) % count;
      final scroll = build.slots[slot];
      final stock = build.quantities[scroll.index];
      final usesArt =
          build.hero == LiteHero.duplicatore &&
          (slot > 0 || stock <= 0 && build.learned.contains(scroll));
      if (build.oculum < scroll.cost ||
          (usesArt ? !build.learned.contains(scroll) : stock <= 0)) {
        continue;
      }
      final modifier =
          (build.weapon.moveset == LiteWeapon.scettro ? 1 + magicBonus : 1.0) *
          (1 + build.power(LitePowerUp.prisma)) *
          _challengeDamageScale(boss.kind, source: boss);
      switch (scroll) {
        case LiteScroll.velo:
          if (build.shield >= 8 || distance > 12) continue;
          build.shield = 15;
        case LiteScroll.onda:
          if (distance > 4.3 + _playerRadius) continue;
          _damagePlayer(19 * modifier, hostileSourceId: boss.id);
        case LiteScroll.richiamo:
          if (distance > 10 || !_summonMirrorEcho(boss, summoned: true)) {
            continue;
          }
        case LiteScroll.falciLunari:
          if (distance > 10) continue;
          _lunarVolley(boss.position, direction, 14 * modifier, enemy: true);
        case LiteScroll.linfaVerde:
          boss.hp = min(boss.maxHp, boss.hp + boss.maxHp * .12);
        case LiteScroll.braceErrante ||
            LiteScroll.spaccaterra ||
            LiteScroll.dardo ||
            LiteScroll.raggioAlPlasma:
          final plasma = scroll == LiteScroll.raggioAlPlasma;
          if (distance > (plasma ? 10 : 12)) continue;
          projectiles.add(
            LiteProjectile(
              position: boss.position,
              direction: direction,
              speed: plasma ? 45 : 17,
              remaining: plasma ? 10 : 12,
              damage: (plasma ? 22 : 24) * modifier,
              fromEnemy: true,
              hostileSourceId: boss.id,
              magic: true,
              kind: plasma
                  ? LiteProjectileKind.plasma
                  : LiteProjectileKind.normal,
            ),
          );
      }
      if (!usesArt) build.quantities[scroll.index]--;
      build.oculum -= scroll.cost;
      build.artCooldown = boss.kind == LiteEnemyKind.luce ? 2.4 : 1.75;
      build.actionCycle = slot + 1;
      return true;
    }
    return false;
  }

  void _fireMirrorWeapon(
    LiteEnemy boss,
    Point<double> direction, [
    double scale = 1,
  ]) {
    final build = boss.mirror!;
    final item = build.weapon.moveset;
    final pyrelStaff =
        build.weapon == LiteWeapon.scettro && build.hero == LiteHero.pyrel;
    final damage =
        build.damage *
        (.78 + (_rushOriginalFloor(boss) ?? stage) * .012) *
        difficulty.enemyStrength *
        scale *
        (build.formRemaining > 0 ? 1.75 : 1) *
        _challengeDamageScale(boss.kind, source: boss);
    switch (item) {
      case LiteWeapon.spadaScudo ||
          LiteWeapon.guanti ||
          LiteWeapon.piccaOssidiana:
        _mirrorMelee(
          boss,
          direction,
          item.range,
          damage,
          minDot: item.thrustArc,
        );
        return;
      case LiteWeapon.doppieLame:
        _mirrorMelee(boss, direction, item.range, damage * .56);
        boss.position = _move(boss.position, direction * 1.05, boss.radius);
        _mirrorMelee(boss, direction, item.range, damage * .56);
        return;
      case LiteWeapon.falceRunica:
        _mirrorMelee(boss, direction, item.range, damage, minDot: .10);
      default:
        break;
    }
    projectiles.add(
      LiteProjectile(
        position: boss.position,
        direction: direction,
        speed: switch (item) {
          LiteWeapon.arco => 23,
          LiteWeapon.pistolaRicognitore => 25,
          LiteWeapon.carabinaImpulsi => 30,
          LiteWeapon.balestraRunica => 29,
          LiteWeapon.falceRunica => 12,
          LiteWeapon.chakram => 21,
          _ => 15,
        },
        remaining: item == LiteWeapon.falceRunica
            ? LiteWeapon.scytheReturnRange
            : item.range,
        damage: switch (item) {
          LiteWeapon.scettro => damage * (1 + magicBonus),
          LiteWeapon.falceRunica => damage * .50,
          _ => damage,
        },
        fromEnemy: true,
        hostileSourceId: boss.id,
        ownerCanHeal: false,
        relicWeapon: build.weapon._thrownRelic,
        magic: item == LiteWeapon.scettro,
        boomerang: item.returns,
        ignites:
            pyrelStaff &&
            _rng.nextInt(100) <
                LiteEmberSentinel.fireChance +
                    LiteEmberSentinel.braciBurnBonus(
                      build.powers[LitePowerUp.braci] ?? 0,
                    ),
        kind: switch (item) {
          LiteWeapon.scettro when pyrelStaff => LiteProjectileKind.fireball,
          LiteWeapon.scettro
              when build.weapon == LiteWeapon.scettro &&
                  build.hero == LiteHero.curatorePeste =>
            LiteProjectileKind._plagueDartAt(build.forgeRank),
          LiteWeapon.falceRunica => LiteProjectileKind.scythe,
          LiteWeapon.chakram => LiteProjectileKind.chakram,
          LiteWeapon.carabinaImpulsi => LiteProjectileKind.pulse,
          LiteWeapon.balestraRunica => LiteProjectileKind.frostBolt,
          LiteWeapon.pistolaRicognitore => LiteProjectileKind.rifleBullet,
          _ => LiteProjectileKind.normal,
        },
      ).._staffSeek = _LiteStaffSeek.start(build.weapon, build.forgeRank),
    );
  }

  void _mirrorMelee(
    LiteEnemy boss,
    Point<double> direction,
    double reach,
    double damage, {
    double minDot = .38,
  }) {
    if (_counterClash(boss, reach, direction: direction, minDot: minDot) ||
        _interceptWithMelee(
          boss.position,
          direction,
          reach,
          minDot: minDot,
          fromEnemy: true,
        )) {
      return;
    }
    for (final clone in _damageableAllies) {
      if (_inArc(
            boss.position,
            direction,
            clone.position,
            reach + .35,
            minDot: minDot,
          ) &&
          !_lineBlocked(boss.position, clone.position)) {
        _hitAlly(clone, damage, hostileSourceId: boss.id);
      }
    }
    if (_inArc(
          boss.position,
          direction,
          position,
          reach + _playerRadius,
          minDot: minDot,
        ) &&
        !_lineBlocked(boss.position, position)) {
      _damagePlayer(damage, hostileSourceId: boss.id);
    }
  }

  void _fireVeyrthSpheres(LiteEnemy boss) {
    for (var i = 0; i < finalSphereCount; i++) {
      final direction = boss.sphereDirection(i);
      final formedAt = boss.position + direction * finalSphereRingRadius;
      final spawn =
          _blocked(formedAt, .12) || _lineBlocked(boss.position, formedAt)
          ? boss.position
          : formedAt;
      projectiles.add(
        LiteProjectile(
          position: spawn,
          direction: direction,
          speed: 7.2,
          remaining: 24,
          damage:
              14 *
              difficulty.enemyStrength *
              _challengeDamageScale(boss.kind, source: boss),
          fromEnemy: true,
          hostileSourceId: boss.id,
          magic: true,
          kind: LiteProjectileKind.veyrthSphere,
        ),
      );
    }
  }

  void _tickFinalBeam(double elapsed) {
    final beam = _activeBeam;
    if (beam == null) return;
    final slice = min(elapsed, beam.remaining);
    beam.remaining = max(0, beam.remaining - slice);
    final target = _enemyAimFrom(beam.origin) - beam.origin;
    if (target.magnitude > .01) {
      final current = atan2(beam.direction.y, beam.direction.x);
      final wanted = atan2(target.y, target.x);
      final difference = (wanted - current + pi) % (2 * pi) - pi;
      final next = current + difference.clamp(-.38 * slice, .38 * slice);
      beam.direction = Point(cos(next), sin(next));
    }
    var distance = _boundBeam(beam.origin, beam.direction);
    LiteObstacle? cover;
    for (final wall in obstacles) {
      final hit = _beamCoverDistance(
        beam.origin,
        beam.direction,
        wall,
        distance,
      );
      if (hit >= distance) continue;
      distance = hit;
      cover = wall;
    }
    beam.end = beam.origin + beam.direction * distance;
    if (cover == null || !identical(cover, beam._cover)) {
      beam.coverContact = 0;
      beam._cover = cover;
    }
    if (cover != null) {
      beam.coverContact += slice;
      if (beam.coverContact + 1e-9 >= finalBeamCoverSeconds) {
        _destroyCover(cover);
        beam._cover = null;
        beam.coverContact = 0;
        message = 'Il raggio di Veyrth ha sfondato il riparo.';
      }
    }
    beam._pulseRemaining -= slice;
    if (beam._pulseRemaining <= 1e-9) {
      beam._pulseRemaining += .42;
      final casters = enemies.where(
        (enemy) => enemy.kind == LiteEnemyKind.veyrth && enemy.hp > 0,
      );
      final caster = beam._casterId != null
          ? casters.where((enemy) => enemy.id == beam._casterId).firstOrNull
          : casters.where((enemy) => enemy.position == beam.origin).firstOrNull ??
                casters.firstOrNull;
      final damage =
          8.0 *
          difficulty.enemyStrength *
          _challengeDamageScale(LiteEnemyKind.veyrth, source: caster) *
          (caster?.liveryPower ?? 1);
      for (final clone in _damageableAllies) {
        if (_beamTouches(beam, clone.position, distance, .30)) {
          _hitAlly(clone, damage, hostileSourceId: caster?.id);
        }
      }
      if (_beamTouches(beam, position, distance, .46)) {
        _damagePlayer(damage, hostileSourceId: caster?.id);
      }
    }
    if (beam.remaining <= 1e-9 || dead) _activeBeam = null;
  }

  void _stopVeyrthBeam(LiteEnemy boss) {
    final caster = _activeBeam?._casterId;
    if (caster == null || caster == boss.id) _activeBeam = null;
  }

  double _boundBeam(Point<double> from, Point<double> direction) {
    var distance = 28.0;
    if (direction.x > 1e-9) {
      distance = min(distance, (width - from.x) / direction.x);
    }
    if (direction.x < -1e-9) distance = min(distance, -from.x / direction.x);
    if (direction.y > 1e-9) {
      distance = min(distance, (height - from.y) / direction.y);
    }
    if (direction.y < -1e-9) distance = min(distance, -from.y / direction.y);
    return distance;
  }

  static double _beamCoverDistance(
    Point<double> from,
    Point<double> direction,
    LiteObstacle wall,
    double limit,
  ) {
    var near = 0.0;
    var far = limit;
    if (direction.x.abs() <= 1e-9) {
      if (from.x < wall.left || from.x > wall.left + wall.width) return limit;
    } else {
      final a = (wall.left - from.x) / direction.x;
      final b = (wall.left + wall.width - from.x) / direction.x;
      near = max(near, min(a, b));
      far = min(far, max(a, b));
    }
    if (direction.y.abs() <= 1e-9) {
      if (from.y < wall.top || from.y > wall.top + wall.height) return limit;
    } else {
      final a = (wall.top - from.y) / direction.y;
      final b = (wall.top + wall.height - from.y) / direction.y;
      near = max(near, min(a, b));
      far = min(far, max(a, b));
    }
    return near <= far ? near : limit;
  }

  static bool _beamTouches(
    LiteBeam beam,
    Point<double> p,
    double reach,
    double radius,
  ) {
    final dx = p.x - beam.origin.x;
    final dy = p.y - beam.origin.y;
    final along = dx * beam.direction.x + dy * beam.direction.y;
    final across = dx * beam.direction.y - dy * beam.direction.x;
    return along >= 0 && along <= reach && across.abs() <= radius;
  }

  static bool _ranged(LiteEnemyKind kind) =>
      kind == LiteEnemyKind.solrel ||
      kind == LiteEnemyKind.scostubandito ||
      kind == LiteEnemyKind.granScostumato ||
      kind == LiteEnemyKind.ragnoSaldatore ||
      kind == LiteEnemyKind.dronePostea ||
      kind == LiteEnemyKind.goblinFango ||
      kind == LiteEnemyKind.goblinColla ||
      kind == LiteEnemyKind.guardianoSolare ||
      kind == LiteEnemyKind.eliteSolare ||
      kind == LiteEnemyKind.diavolo ||
      kind == LiteEnemyKind.veyrth;

  static bool _usesRangedWeapon(LiteEnemy enemy) =>
      switch (enemy.mirror?.weapon.moveset) {
        null => _ranged(enemy.kind),
        LiteWeapon.spadaScudo ||
        LiteWeapon.guanti ||
        LiteWeapon.doppieLame ||
        LiteWeapon.piccaOssidiana => false,
        _ => true,
      };

  bool _hasAttackLunge(LiteEnemyKind kind) => switch (kind) {
    LiteEnemyKind.miruscyrus ||
    LiteEnemyKind.rasvyr ||
    LiteEnemyKind.orbryx ||
    LiteEnemyKind.lupoLunare ||
    LiteEnemyKind.goblinColtello ||
    LiteEnemyKind.demoneMinore ||
    LiteEnemyKind.armadilloCorazzato ||
    LiteEnemyKind.demoneMaggiore => true,
    _ => false,
  };

  static double _basicEnemyWindup(LiteEnemyKind kind) => switch (kind) {
    LiteEnemyKind.granScostumato => 1.05,
    LiteEnemyKind.ragnoSaldatore => .72,
    LiteEnemyKind.miruscyrus => .46,
    LiteEnemyKind.rasvyr => .53,
    LiteEnemyKind.orbryx => .62,
    LiteEnemyKind.lupoLunare => .48,
    LiteEnemyKind.goblinFango || LiteEnemyKind.goblinColla => .78,
    LiteEnemyKind.goblinColtello => .27,
    LiteEnemyKind.reGoblin => .31,
    LiteEnemyKind.guardianoSolare => 1.10,
    LiteEnemyKind.custodeLunare => .86,
    LiteEnemyKind.moscaCampana => .52,
    LiteEnemyKind.solrel => .72,
    LiteEnemyKind.armadilloCorazzato => .43,
    LiteEnemyKind.pustryth => litePustrythWindup,
    LiteEnemyKind.patalpa => LitePatalpaCombat.shovelWindup,
    LiteEnemyKind.eliteSolare || LiteEnemyKind.eliteLunare => .66,
    _ => kind.elite ? .52 : .34,
  };

  double _openingPartyDamage(
    double damage,
    bool openingAttack, [
    LiteClone? recipient,
  ]) {
    if (!coopOpeningDamageBalance ||
        !openingAttack ||
        recipient != null &&
            (recipient is! LiteCoopFighter || recipient.hired)) {
      return damage;
    }
    return damage * const [1.0, 1.15, 1.25, 1.35, 1.45, 1.55][playerCount - 1];
  }

  void _resolveEnemyAttack(LiteEnemy enemy, bool ranged) {
    final target = enemy.attackTarget ?? position;
    final direction = _unit(target - enemy.position);
    final kind = enemy.kind;
    final attackFloor = _rushOriginalFloor(enemy) ?? stage;
    final scale =
        difficulty.enemyStrength * (1 + .12 * max(0, attackFloor - 1));
    final rawDamage =
        enemy.attackDamage *
        scale *
        difficulty._enemyAttackPower *
        _seedEnemyScale *
        (1 + challengeBonus(attackFloor, kind).damage / 100) *
        _rushDamageRatio(enemy);
    final damage =
        kind == LiteEnemyKind.goblinFango || kind == LiteEnemyKind.goblinColla
        ? min(rawDamage, 7 / _floorDamageScale)
        : rawDamage;
    final recovery = switch (kind) {
      LiteEnemyKind.granScostumato => 2.05,
      LiteEnemyKind.ragnoSaldatore => 2.2,
      LiteEnemyKind.dronePostea => 1.15,
      LiteEnemyKind.miruscyrus => 1.3,
      LiteEnemyKind.reGoblin ||
      LiteEnemyKind.goblinFango ||
      LiteEnemyKind.goblinColla => 1.8,
      LiteEnemyKind.goblinColtello => .92,
      LiteEnemyKind.moscaCampana => 1.90,
      LiteEnemyKind.solrel => 1.28,
      LiteEnemyKind.armadilloCorazzato => 1.45,
      LiteEnemyKind.pustryth => 2.25,
      LiteEnemyKind.patalpa => LitePatalpaCombat.shovelRecovery,
      _ => ranged ? 1.35 : 1.15,
    };
    final crabMove = kind == LiteEnemyKind.sacrycrab
        ? enemy._finishCrabMove()
        : null;
    enemy.cooldown =
        kind == LiteEnemyKind.patalpa || crabMove == LiteSunkenCrabMove.lapyguard
        ? recovery
        : difficulty._attackRecovery(
            recovery,
            _basicEnemyWindup(kind),
            responseScale: isFloorWingEnemy(enemy) ? .85 : 1,
          );
    if (crabMove != null) enemy.combatCycle++;
    if (crabMove == LiteSunkenCrabMove.lapyguard) {
      enemy._lapyguardShield = enemy.lapyguardCapacity;
      return;
    }
    if (kind == LiteEnemyKind.patalpa) {
      _resolvePatalpaShovel(enemy, damage);
      return;
    }
    if (kind == LiteEnemyKind.solrel) {
      _solrelVolley(enemy.position, direction, damage, hostile: enemy.id);
      return;
    }
    if (kind == LiteEnemyKind.pustryth) {
      _putridWeb(
        enemy.position,
        direction,
        reach: _pustrythReach(enemy),
        damage: damage,
        open: false,
        caster: enemy,
      );
      return;
    }
    if (kind.bellFly) {
      _hostileBell(enemy, direction, 3.25, damage);
      return;
    }
    if (kind.armoredArmadillo) _hostileArmadilloCue(enemy, direction);
    if (kind == LiteEnemyKind.guardianoSolare ||
        kind == LiteEnemyKind.eliteSolare) {
      _solarVolley(enemy, direction, damage);
      return;
    }
    if (kind == LiteEnemyKind.diavolo) {
      for (final spread in [-.28, 0.0, .28]) {
        final bend = _rotate(direction, spread);
        projectiles.add(
          LiteProjectile(
            position: enemy.position,
            direction: bend,
            speed: 12,
            remaining: 14,
            damage: damage * .73,
            kind: LiteProjectileKind.fireball,
            fromEnemy: true,
            hostileSourceId: enemy.id,
            magic: true,
            bounces: 1,
          ),
        );
      }
      return;
    }
    if (kind == LiteEnemyKind.demoneIntermedio ||
        kind == LiteEnemyKind.custodeLunare) {
      _astralImpact(
        enemy.position + direction * .9,
        2.7,
        damage,
        hostileSourceId: enemy.id,
      );
      return;
    }
    if (ranged) {
      _fireEnemyProjectile(enemy, direction, damage);
      return;
    }
    final reach = (1.35 + enemy.radius) * (enemy.profile?.reachScale ?? 1);
    if (_counterClash(enemy, reach) ||
        _interceptWithMelee(
          enemy.position,
          direction,
          reach,
          minDot: -1,
          fromEnemy: true,
        )) {
      return;
    }
    for (final clone in _damageableAllies) {
      if (_distance(enemy.position, clone.position) <= reach &&
          !_lineBlocked(enemy.position, clone.position)) {
        final before = clone.hp;
        _hitAlly(
          clone,
          _openingPartyDamage(damage, enemy._openingPartyAttack, clone),
          element: crabMove?.element,
          hostileSourceId: enemy.id,
        );
        if (kind == LiteEnemyKind.reGoblin &&
            clone.hp < before &&
            clone.hp > 0 &&
            clone is LiteCoopFighter) {
          clone._night.stun = .6;
          clone._dashRemaining = 0;
          clone._windup = 0;
          clone._block.held = false;
        }
      }
    }
    if (_distance(enemy.position, position) <= reach &&
        !_lineBlocked(enemy.position, position)) {
      final before = hp;
      _damagePlayer(
        _openingPartyDamage(damage, enemy._openingPartyAttack),
        element: crabMove?.element,
        hostileSourceId: enemy.id,
      );
      if (kind == LiteEnemyKind.reGoblin && hp < before && hp > 0) {
        _night.stun = .6;
        _burstTime = _windup = 0;
        _block.held = false;
      }
    }
  }

  void _fireEnemyProjectile(
    LiteEnemy enemy,
    Point<double> direction,
    double damage,
  ) {
    final kind = enemy.kind;
    if (kind == LiteEnemyKind.goblinFango ||
        kind == LiteEnemyKind.goblinColla) {
      projectiles.add(
        LiteProjectile(
          position: enemy.position,
          direction: direction,
          speed: 9.5,
          remaining: 8.5,
          damage: damage,
          kind: kind == LiteEnemyKind.goblinColla
              ? LiteProjectileKind.glue
              : LiteProjectileKind.mud,
          fromEnemy: true,
          hostileSourceId: enemy.id,
        ),
      );
      return;
    }
    if (kind == LiteEnemyKind.dronePostea) {
      final side = Point(-direction.y, direction.x) * .085;
      for (final shot in [_unit(direction + side), _unit(direction - side)]) {
        projectiles.add(
          LiteProjectile(
            position: enemy.position,
            direction: shot,
            speed: 13,
            remaining: 10,
            damage: damage * .65,
            fromEnemy: true,
            hostileSourceId: enemy.id,
            kind: LiteProjectileKind.pulse,
          ).._openingPartyAttack = enemy._openingPartyAttack,
        );
      }
      return;
    }
    final captureKind = LiteProjectile._banditCaptureKinds[kind];
    projectiles.add(
      LiteProjectile(
        position: enemy.position,
        direction: direction,
        speed: switch (kind) {
          LiteEnemyKind.granScostumato => 10.5,
          LiteEnemyKind.ragnoSaldatore => 45,
          _ => 8.6,
        },
        remaining:
            (switch (kind) {
              LiteEnemyKind.granScostumato => 16.0,
              LiteEnemyKind.ragnoSaldatore => 10.0,
              _ => 12.0,
            }) *
            (enemy.profile?.reachScale ?? 1),
        damage: damage,
        fromEnemy: true,
        hostileSourceId: enemy.id,
        banditCapture: captureKind != null,
        kind:
            captureKind ??
            (kind == LiteEnemyKind.ragnoSaldatore
                ? LiteProjectileKind.plasma
                : LiteProjectileKind.normal),
      ).._openingPartyAttack = enemy._openingPartyAttack,
    );
  }

  Point<double> _chooseLane(
    Point<double> at,
    Point<double> heading,
    double step,
    double radius, {
    required bool rightFirst,
  }) {
    final direct = _move(at, heading * step, radius);
    if (_distanceSquared(at, direct) > _square(step * .68)) return direct;
    final sign = rightFirst ? 1.0 : -1.0;
    var best = direct;
    var clearance = _distanceSquared(at, direct);
    for (final turn in [.72 * sign, -.72 * sign, 1.43 * sign, -1.43 * sign]) {
      final alternate = _rotate(heading, turn);
      final candidate = _move(at, alternate * step, radius);
      final safeAhead = _move(candidate, alternate * .48, radius);
      final room =
          _distanceSquared(candidate, at) +
          .022 * _distanceSquared(safeAhead, candidate);
      if (room > clearance) {
        clearance = room;
        best = candidate;
      }
      if (_distanceSquared(at, best) > _square(step * .9) &&
          !_blocked(safeAhead, radius))
        break;
    }
    return best;
  }

  LiteEnemy? _companionTarget(LiteClone clone, Point<double> owner) {
    final ordered = _companionCue(_companionPlayerId(clone));
    if (ordered != null && !_enemyIntangible(ordered)) return ordered;
    LiteEnemy? chosen;
    var best = double.infinity;
    final ranged =
        clone.weapon.range > 5 && clone.weapon != LiteWeapon.boomerang;
    for (final foe in enemies) {
      if (foe.hp <= 0 || _enemyIntangible(foe)) continue;
      final distance = _distance(clone.position, foe.position);
      final clearance = _lineBlocked(clone.position, foe.position)
          ? (ranged ? 5.0 : 2.0)
          : 0.0;
      final threatensOwner = _distanceSquared(foe.position, owner) < 9;
      final score =
          distance +
          clearance +
          foe.hp / foe.maxHp * 1.8 -
          (threatensOwner ? 2.8 : 0);
      if (score < best) {
        best = score;
        chosen = foe;
      }
    }
    return chosen;
  }

  void _cloneTick(LiteClone clone, double elapsed) {
    if (clone.assassinDecoy) {
      _tickAssassinDecoy(clone, elapsed);
      return;
    }
    if (clone.forgedWeapon) {
      _tickForgedWeapon(clone, elapsed);
      return;
    }
    final owner = _escortOwnerById(clone.ownerId);
    if (clone.ownerId != 0 && owner?.connected != true) {
      _stopPetDash(clone);
      return;
    }
    if (clone._escortSkillCooldown > 0) {
      clone._escortSkillCooldown = max(0, clone._escortSkillCooldown - elapsed);
    }
    if (_advancePetDash(clone, elapsed)) return;
    elapsed *= clone.conditions._pace;
    final ownerPosition = owner?.position ?? position;
    if (clone.capturedMonster case final creature?) {
      _tickCapturedMonster(clone, creature, ownerPosition, elapsed);
      return;
    }
    if (clone.companion == LiteCompanion.bunnys) {
      final toOwner = ownerPosition + const Point(-.9, 1.4) - clone.position;
      if (clone._preparingPose == 0 && toOwner.magnitude > 3.8) {
        final threat = _companionTarget(clone, ownerPosition);
        if (threat != null &&
            _tryPetDash(clone, threat, _unit(toOwner), toOwner.magnitude - 1)) {
          return;
        }
      }
      _tickPetBunnys(clone, elapsed);
      return;
    }
    clone._preparingPose = 0;
    final rooms = clone.recruitedFloor == null
        ? ((owner?.level ?? level) - 1).clamp(0, 12)
        : (stage - clone.recruitedFloor! + actRoom + thirdRoom).clamp(0, 12);
    final levelTraining = (clone.level - 1).clamp(0, 12);
    final training = clone.companion == null
        ? (clone.summoned ? levelTraining * .04 : 0.0)
        : max(rooms, levelTraining) * .04;
    final paceScale = clone.companion == null
        ? 1.0
        : 1 +
              _power(LitePowerUp.legameVigile) +
              training * .45 +
              _profileBonus(LitePermanentUpgrade.passoCompagno, owner) / 100;
    final rare = clone.rarePetAttributes;
    final attackTempo =
        1 + max(0, (rare?.materia ?? 0) - 10).clamp(0, 60) * .004;
    final artTempo = 1 + max(0, (rare?.oculum ?? 0) - 10).clamp(0, 60) * .004;
    clone.cooldown = max(
      0,
      clone.cooldown -
          elapsed *
              paceScale *
              attackTempo *
              _divoramituAllyAttack(clone.position),
    );
    clone._burrowCooldown = max(
      0,
      clone._burrowCooldown - elapsed * artTempo / arenaSpeed,
    );
    _frontierPetWard(clone, owner);
    final enemy = _companionTarget(clone, ownerPosition);
    if (clone.companion == LiteCompanion.divoramituMini &&
        _tickPetDivoramitu(clone, enemy, ownerPosition, training, elapsed)) {
      return;
    }
    final movementTime = _alliedMovementTime(elapsed);
    final pace =
        movementTime *
        4.7 *
        paceScale *
        this.terrainSpeedAt(clone.position, enemy: false) *
        _divoramituAllyPace(clone.position);
    if (enemy == null ||
        (clone.companion != LiteCompanion.lupoAlleato &&
            _distanceSquared(clone.position, ownerPosition) > 150)) {
      final angle = (clone.id % 8) * pi / 4;
      final goal = ownerPosition + Point(cos(angle), sin(angle)) * 1.48;
      final delta = goal - clone.position;
      if (enemy != null &&
          _tryPetDash(clone, enemy, _unit(delta), delta.magnitude - 1.0)) {
        return;
      }
      if (delta.magnitude > sqrt(.40)) {
        clone.position = _chooseLane(
          clone.position,
          _unit(goal - clone.position),
          pace,
          .35,
          rightFirst: clone.id.isEven,
        );
      }
      return;
    }
    final close =
        _distanceSquared(clone.position, enemy.position) <=
            _square(clone.weapon.range * .8) &&
        !_lineBlocked(clone.position, enemy.position);
    final direction = _unit(enemy.position - clone.position);
    if (LiteErrato.forCompanion(clone.companion) case final wrong? when close) {
      if (clone.cooldown == 0)
        _erratoAllyStrike(clone, wrong, enemy, direction, training);
      return;
    }
    if (_escortSignatureStrike(clone, enemy, direction)) return;
    final ranged =
        clone.weapon.range > 5 && clone.weapon != LiteWeapon.boomerang;
    if (ranged && _distanceSquared(clone.position, enemy.position) < 9) {
      if (_tryPetDash(clone, enemy, direction * -1, 2.2, evasive: true)) return;
      final retreat = _move(
        clone.position,
        direction * (-movementTime * 3.6 * paceScale),
        .35,
      );
      if (retreat != clone.position) {
        clone.position = retreat;
        return;
      }
    }
    if (close && clone.cooldown > 0) {
      if (clone.companion?.isSkeleton ?? false) {
        final anticipation = ranged ? .24 : .18;
        if (clone.cooldown < anticipation) {
          clone._preparingPose = 1 - clone.cooldown / anticipation;
          clone._poseAim = direction;
        }
      }
      return;
    }
    if (!close) {
      final gap = clone.position.distanceTo(enemy.position);
      if (_tryPetDash(
        clone,
        enemy,
        direction,
        gap - clone.weapon.range * .65,
      )) {
        return;
      }
      clone.position = _chooseLane(
        clone.position,
        direction,
        pace,
        .35,
        rightFirst: clone.id.isEven,
      );
      return;
    }
    if (clone.companion == LiteCompanion.goblinFango ||
        clone.companion == LiteCompanion.goblinColla) {
      clone.cooldown = 1.8;
      clone._poseAim = direction;
      clone._swing = .23;
      projectiles.add(
        LiteProjectile(
          position: clone.position,
          direction: direction,
          speed: 10,
          remaining: 8.5,
          damage: min(7, 5 * clone.damageScale * (1 + training)),
          kind: clone.companion == LiteCompanion.goblinColla
              ? LiteProjectileKind.glue
              : LiteProjectileKind.mud,
          ownerCanHeal: false,
          sourceCloneId: clone.id,
        ),
      );
      return;
    }
    if (_wildPetStrike(clone, enemy, direction, training) ||
        _frontierPetStrike(clone, direction, training) ||
        _petSignatureStrike(clone, enemy, direction, training)) {
      return;
    }
    final cannon = clone.companion == LiteCompanion.granScostumato;
    clone.cooldown = cannon ? 2.2 : clone.weapon.cooldown * 1.22;
    clone._poseAim = direction;
    clone._swing = .23;
    if (cannon) {
      projectiles.add(
        LiteProjectile(
          position: clone.position,
          direction: direction,
          speed: 14,
          remaining: 15,
          damage:
              LiteCompanion.granScostumato.damage *
              clone.damageScale *
              (1 + training),
          kind: LiteProjectileKind.cannon,
          ownerCanHeal: false,
          sourceCloneId: clone.id,
        ),
      );
      return;
    }
    if (clone.companion == LiteCompanion.guardianoLunare) {
      if (_lineBlocked(clone.position, enemy.position)) return;
      _hitEnemy(
        enemy,
        LiteCompanion.guardianoLunare.damage *
            clone.damageScale *
            (1 + training),
        ownerCanHeal: false,
        sourceCloneId: clone.id,
      );
      if (enemy.hp > 0) this._ram(enemy, clone.position, 12);
      return;
    }
    _weaponAction(
      clone.position,
      direction,
      clone.weapon,
      (clone.companion?.damage ??
              (clone.summoned
                  ? 8
                  : owner == null
                  ? _damageFor(clone.weapon)
                  : 8.0 +
                        clone.weapon.damageBonus +
                        owner.permanentDamage +
                        2 * (owner.level - 1))) *
          clone.damageScale *
          (1 + training),
      ownerCanHeal: false,
      sourceCloneId: clone.id > 0 ? clone.id : null,
    );
  }

  LiteEnemy? _nearestEnemy(
    Point<double> from, {
    Set<int> skip = const {},
    LiteProjectile? projectile,
  }) {
    LiteEnemy? closest;
    var best = double.infinity;
    final mayTargetFauna =
        projectile != null &&
        (projectile.ownerCanHeal ||
            _coopFighterById(projectile.sourceCloneId) != null) &&
        faunaAggressiveFor(_coopFighterById(projectile.sourceCloneId));
    for (final enemy in mayTargetFauna ? _attackableCreatures : enemies) {
      if (enemy.hp <= 0 ||
          skip.contains(enemy.id) ||
          isGhostPossessedBody(enemy) ||
          _enemyIntangible(enemy)) {
        continue;
      }
      final distance = _distanceSquared(from, enemy.position);
      if (distance < best) {
        best = distance;
        closest = enemy;
      }
    }
    return closest;
  }

  bool _interceptWithMelee(
    Point<double> origin,
    Point<double> direction,
    double reach, {
    double minDot = .38,
    bool fromEnemy = false,
  }) {
    LiteProjectile? intercepted;
    var nearest = (reach + .24) * (reach + .24);
    for (final shot in projectiles) {
      if (shot.remaining <= 0 || shot.fromEnemy == fromEnemy) continue;
      final distance = _distanceSquared(origin, shot.position);
      if (distance > nearest ||
          !_inArc(
            origin,
            direction,
            shot.position,
            reach + .24,
            minDot: minDot,
          ) ||
          _lineBlocked(origin, shot.position)) {
        continue;
      }
      intercepted = shot;
      nearest = distance;
    }
    if (intercepted == null) return false;
    intercepted.remaining = 0;
    _recordImpact(LiteImpactTarget.clash, 0, intercepted.position);
    return true;
  }

  void _clashProjectiles(double elapsed) {
    for (final playerShot in projectiles) {
      if (playerShot.fromEnemy ||
          playerShot.remaining <= 0 ||
          playerShot.age < 0 ||
          playerShot.eggFuse != null)
        continue;
      final from = playerShot.position;
      final playerStep =
          playerShot.direction *
          min(playerShot.remaining, playerShot.speed * elapsed);
      var firstContact = double.infinity;
      LiteProjectile? intercepted;
      for (final enemyShot in projectiles) {
        if (!enemyShot.fromEnemy || enemyShot.remaining <= 0) continue;
        final separation = from - enemyShot.position;
        final enemyStep =
            enemyShot.direction *
            min(
              enemyShot.remaining,
              enemyShot.speed * _pocketWatchShotTime(enemyShot, elapsed),
            );
        final relative = playerStep - enemyStep;
        final speedSquared = _square(relative.x) + _square(relative.y);
        final fraction = speedSquared <= 1e-9
            ? 0.0
            : (-(separation.x * relative.x + separation.y * relative.y) /
                      speedSquared)
                  .clamp(0.0, 1.0);
        if (fraction >= firstContact) continue;
        final radius =
            playerShot.kind == LiteProjectileKind.cannon ||
                enemyShot.kind == LiteProjectileKind.cannon
            ? .40
            : .28;
        if ((separation + relative * fraction).magnitude > radius ||
            _blocked(from + playerStep * fraction, .12) ||
            _blocked(enemyShot.position + enemyStep * fraction, .12)) {
          continue;
        }
        firstContact = fraction;
        intercepted = enemyShot;
      }
      if (intercepted != null) {
        playerShot.remaining = intercepted.remaining = 0;
        final at = from + playerStep * firstContact;
        _recordImpact(LiteImpactTarget.clash, 0, at);
        final sparks = _power(LitePowerUp.braci);
        if (sparks > 0) {
          for (final enemy in enemies) {
            if (_distanceSquared(at, enemy.position) <= 4 &&
                !_lineBlocked(at, enemy.position)) {
              _hitEnemy(enemy, sparks, ownerCanHeal: false);
            }
          }
        }
      }
    }
  }

  void _projectileTick(LiteProjectile projectile, double elapsed) {
    if (projectile.remaining <= 0) return;
    if (_tctMatch != null &&
        !projectile.fromEnemy &&
        !_tctCanAttack(projectile.sourceCloneId)) {
      projectile.remaining = 0;
      return;
    }
    if (_finalBossDefeated && !inThirdAct && projectile.fromEnemy) {
      projectile.remaining = 0;
      return;
    }
    projectile.age += elapsed;
    if (projectile.age < 0) return;
    final egg = projectile.kind == LiteProjectileKind.egg ||
        projectile.kind == LiteProjectileKind.posteaEgg;
    if (egg) {
      if (projectile.eggFuse == null &&
          (projectile.direction.magnitude <= 1e-9 || projectile.speed <= 0)) {
        projectile.eggFuse = .9;
      }
      _tickEgg(projectile, elapsed);
      return;
    }
    if (projectile.kind == LiteProjectileKind.posteaRay) {
      _steerPosteaRay(projectile, elapsed);
    }
    if (projectile.kind == LiteProjectileKind.pattoFiamma) {
      final target = _nearestEnemy(projectile.position, projectile: projectile);
      if (target != null &&
          target.position.distanceTo(projectile.position) < 6.5 &&
          !_lineBlocked(projectile.position, target.position)) {
        final desired = _unit(target.position - projectile.position);
        projectile.direction = _unit(
          projectile.direction + desired * (4.2 * elapsed),
        );
      }
    }
    if (projectile.kind == LiteProjectileKind.spiral) {
      projectile.direction = _rotate(projectile.direction, .91 * elapsed);
    }
    final routed = projectile.chakramAim != null;
    if (projectile.boomerang && !routed) {
      if (projectile.returning) {
        final returnTo = projectileReturnTarget(projectile);
        if (_distanceSquared(projectile.position, returnTo) < .58 * .58) {
          projectile.remaining = 0;
          return;
        }
        projectile.direction = _unit(returnTo - projectile.position);
      } else if (!projectile.fromEnemy &&
          projectile.kind != LiteProjectileKind.scythe &&
          projectile.age > .16) {
        final enemy = _nearestEnemy(
          projectile.position,
          projectile: projectile,
        );
        if (enemy != null && !projectile.hit.contains(enemy.id)) {
          final bend = _unit(enemy.position - projectile.position);
          projectile.direction = _unit(
            projectile.direction + bend * (elapsed * 4),
          );
        }
      }
    }
    final Point<double> next;
    final stalled = !routed &&
        (projectile.direction.magnitude <= 1e-9 || projectile.speed <= 0);
    if (routed) {
      final target = _chakramPoint(projectile, elapsed);
      if (target == null) {
        projectile.remaining = 0;
        return;
      }
      next = target;
    } else {
      next =
          projectile.position +
          projectile.direction *
              min(projectile.remaining, projectile.speed * elapsed);
    }
    if (projectile._isMegaPolloShot &&
        !_megaPolloSameArea(projectile.origin, next)) {
      projectile.remaining = 0;
      return;
    }
    final travelled = next.distanceTo(projectile.position);
    final cannon = projectile.kind == LiteProjectileKind.cannon;
    final hitRadius = cannon ? .24 : .12;
    if (inExplorationAtrium(next) != inExplorationAtrium(projectile.position)) {
      if (!projectile.fromEnemy && next.x != projectile.position.x) {
        for (final barrier in obstacles) {
          if (!barrier.atriumBarrier) continue;
          final fraction =
              ((barrier.center.x - projectile.position.x) /
                      (next.x - projectile.position.x))
                  .clamp(0.0, 1.0);
          final impact =
              projectile.position + (next - projectile.position) * fraction;
          if (!barrier.visibleAt(impact, hitRadius)) continue;
          _breakObstacle(
            barrier,
            cannon ? max(barrier.hp, projectile.damage) : projectile.damage,
            projectile.origin,
            partyAttack: true,
            sourceCloneId: projectile.sourceCloneId,
          );
          break;
        }
      }
      projectile.remaining = 0;
      return;
    }
    if (_blocked(next, hitRadius)) {
      for (final wall in obstacles) {
        if (wall.breakable && wall.visibleAt(next, hitRadius)) {
          _breakObstacle(
            wall,
            cannon ? max(wall.hp, projectile.damage) : projectile.damage,
            projectile.origin,
            partyAttack:
                !projectile.fromEnemy &&
                (projectile.ownerCanHeal ||
                    _coopFighterById(projectile.sourceCloneId) != null),
            sourceCloneId: projectile.sourceCloneId,
          );
          break;
        }
      }
      if (!cannon || _blocked(next, hitRadius)) {
        if (projectile.kind.ricochets && projectile.bounces > 0) {
          final at = projectile.position;
          final xBlocked = _blocked(Point(next.x, at.y), hitRadius);
          final yBlocked = _blocked(Point(at.x, next.y), hitRadius);
          final vector = projectile.direction;
          projectile.direction = Point(
            xBlocked || !yBlocked ? -vector.x : vector.x,
            yBlocked || !xBlocked ? -vector.y : vector.y,
          );
          projectile.bounces--;
          projectile.remaining -= travelled;
          return;
        }
        if (routed) {
          projectile
            ..chakramAim = null
            ..returning = false;
        }
        _stopProjectile(projectile);
        return;
      }
    }
    if (projectile.kind == LiteProjectileKind.posteaRay &&
        _ignitePosteaEgg(projectile, next)) {
      projectile.remaining = 0;
      return;
    }
    if (_pinataProjectile(projectile, next)) {
      projectile.remaining = 0;
      return;
    }
    final before = projectile.position;
    projectile.position = next;
    projectile.remaining -= travelled;
    _irideProjectileContact(projectile, next);
    if (projectile.kind == LiteProjectileKind.bomb) {
      if (stalled) {
        projectile.remaining = 0;
      } else if (projectile.remaining <= 1e-9) {
        _stopProjectile(projectile);
      }
      return;
    }
    if (projectile.fromEnemy) {
      final segugio = projectile._isMegaPolloSegugio;
      final radiusSquared = _square(cannon ? .68 : _playerRadius);
      bool hitsGhost(Point<double> position, int actor) =>
          _controlledGhostBody(actor)?.hitboxContains(next) ??
          (_distanceSquared(next, position) <= radiusSquared);
      if (!segugio &&
          isGhost() &&
          hitsGhost(position, 0) &&
          projectile.hit.add(-1)) {
        final possessed = _controlledGhostBody(0) != null;
        _damageGhost(
          projectile.damage,
          hitConditions: projectile._conditionsOnHit,
        );
        if (possessed && !projectile.boomerang) {
          _stopProjectile(projectile);
          return;
        }
      }
      for (final clone in _damageableAllies) {
        if (!segugio &&
            clone is LiteCoopFighter &&
            isGhost(clone) &&
            hitsGhost(clone.position, clone.id) &&
            projectile.hit.add(-clone.id - 2)) {
          final possessed = _controlledGhostBody(clone.id) != null;
          _damageGhost(
            projectile.damage,
            fighter: clone,
            hitConditions: projectile._conditionsOnHit,
          );
          if (possessed && !projectile.boomerang) {
            _stopProjectile(projectile);
            return;
          }
        }
        if (clone.hp > 0 &&
            !(clone is LiteCoopFighter && clone.protected) &&
            _distanceSquared(next, clone.position) <=
                _square(cannon ? .62 : .43) &&
            (!segugio || _megaPolloCanTarget(projectile, clone))) {
          final subject = -clone.id - 2;
          if (projectile.hit.contains(subject)) continue;
          if (projectile.boomerang) projectile.hit.add(subject);
          if (clone is LiteCoopFighter &&
              _rollMateriaDodge(projectile, clone)) {
            continue;
          }
          if (projectile.kind == LiteProjectileKind.mud &&
              clone is LiteCoopFighter)
            clone._night.mud = .9;
          final previousLife = clone.hp;
          _hitAlly(
            clone,
            _openingPartyDamage(
              projectile.damage,
              projectile._openingPartyAttack,
              clone,
            ),
            banditShot: projectile.nonLethal || projectile.banditCapture,
            bellStrike: projectile._bellStrike,
            hitConditions: projectile._conditionsOnHit,
            hostileSourceId: projectile.hostileSourceId ?? projectile.sourceCloneId,
          );
          if (projectile.kind == LiteProjectileKind.solrelDisc &&
              clone.hp > 0 &&
              clone.hp < previousLife) {
            _solrelPetrifyAlly(projectile, clone);
          }
          if (!projectile.boomerang) {
            _stopProjectile(projectile);
            return;
          }
        }
      }
      if (!hostDown &&
          !invulnerable &&
          !projectile.hit.contains(-1) &&
          _distanceSquared(next, position) <=
              _square(cannon ? .68 : _playerRadius) &&
          (!segugio || _megaPolloCanTarget(projectile, null)) &&
          !_rollMateriaDodge(projectile)) {
        if (projectile.boomerang) projectile.hit.add(-1);
        final previousLife = hp;
        if (projectile.kind == LiteProjectileKind.mud) _night.mud = .9;
        _damagePlayer(
          _openingPartyDamage(projectile.damage, projectile._openingPartyAttack),
          banditShot: projectile.nonLethal || projectile.banditCapture,
          bellStrike: projectile._bellStrike,
          hitConditions: projectile._conditionsOnHit,
          hostileSourceId: projectile.hostileSourceId ?? projectile.sourceCloneId,
        );
        if (projectile.kind == LiteProjectileKind.solrelDisc &&
            hp > 0 &&
            hp < previousLife) {
          _solrelPetrifyAlly(projectile, null);
        }
        if (!projectile.boomerang) {
          _stopProjectile(projectile);
          return;
        }
        if (projectile.returning &&
            projectile.kind == LiteProjectileKind.scythe) {
          final direction = _unit(projectile.origin - position);
          position = _move(position, direction * .90, _playerRadius);
        }
      }
      if (stalled) {
        projectile.remaining = 0;
      } else if (projectile.remaining <= 1e-9) {
        _stopProjectile(projectile);
      }
      return;
    }
    if (_tctMatch != null &&
        _tctProjectileContact(projectile, before, next, cannon ? .62 : .43)) {
      _stopProjectile(projectile);
      return;
    }
    for (final clone in clones) {
      if (clone.corrupted &&
          clone.hp > 0 &&
          clone.position.distanceTo(next) < .56 &&
          projectile.hit.add(clone.id)) {
        final lifeBefore = clone.hp;
        _hitRedAlly(clone, projectile.damage);
        clone.conditions._onLandedHit(
          projectile._conditionsOnHit,
          lifeBefore - clone.hp,
          clone.hp,
        );
        if (!projectile.boomerang) {
          _stopProjectile(projectile);
          return;
        }
      }
    }
    for (final enemy in _attackableCreatures) {
      if (enemy.hp <= 0 ||
          isGhostPossessedBody(enemy) ||
          !enemy.hitboxContains(next) ||
          projectile.hit.contains(enemy.id)) {
        continue;
      }
      // A bow target must be inside the range set when the arrow was fired.
      // For a straight shot, distance travelled plus remaining is that range.
      if (!projectile.magic &&
          !projectile.boomerang &&
          projectile.kind == LiteProjectileKind.normal &&
          _distanceSquared(projectile.origin, enemy.position) >
              _square(
                projectile.origin.distanceTo(next) +
                    projectile.remaining +
                    1e-9,
              )) {
        continue;
      }
      if (_enemyIntangibility(enemy) case final reason?) {
        if (projectile.ownerCanHeal ||
            _coopFighterById(projectile.sourceCloneId) != null) {
          _recordIntangible(enemy, reason);
        }
        continue;
      }
      projectile.hit.add(enemy.id);
      if (projectile.kind == LiteProjectileKind.mud) enemy.muddied = .9;
      final previousLife = enemy.hp;
      _hitEnemy(
        enemy,
        projectile.damage,
        ownerCanHeal: projectile.ownerCanHeal,
        sourceCloneId: projectile.sourceCloneId,
        lusierVolley: projectile.lusierVolley,
        impactFrom: projectile.origin,
        targetedBoarBelly: enemy._projectileTouchesBoarBelly(next),
        briganteBoost: projectile.briganteFlame == 0,
        hitConditions: projectile._conditionsOnHit,
        hitElement: switch (projectile.kind) {
          LiteProjectileKind.plagueAcidDart => _LiteHitElement.plagueAcid,
          _ when projectile.magic => _LiteHitElement.magic,
          _ => _LiteHitElement.physical,
        },
      );
      if (projectile.briganteFlame == 1) {
        _splitBriganteFlame(projectile, enemy);
        _stopProjectile(projectile);
        return;
      }
      if (projectile.kind == LiteProjectileKind.solrelDisc &&
          enemy.hp > 0 &&
          enemy.hp < previousLife) {
        _solrelPetrifyEnemy(projectile, enemy);
      }
      if (projectile.kind == LiteProjectileKind.rifleCritical) {
        final skills = projectile.ownerCanHeal
            ? _bandit
            : _banditForFighter(projectile.sourceCloneId);
        if (skills != null) skills.dodgeReady = true;
        message = 'Fucile schivata · prossimo scatto intangibile.';
      }
      if (projectile.kind == LiteProjectileKind.frostBolt &&
          enemy.hp > 0 &&
          !enemy.kind.boss &&
          !enemy.kind.elite) {
        enemy.hitFlash = max(enemy.hitFlash, .64);
      }
      if (projectile.returning &&
          projectile.kind == LiteProjectileKind.scythe &&
          enemy.hp > 0) {
        final direction = _unit(
          projectileReturnTarget(projectile) - enemy.position,
        );
        enemy.position = _moveEnemyFromImpact(enemy, direction * .90);
      }
      final canPierce =
          projectile.kind == LiteProjectileKind.pulse &&
          projectile.hit.length < 2;
      if (projectile.kind.ricochets && projectile.bounces > 0) {
        final target = _nearestEnemy(
          next,
          skip: projectile.hit,
          projectile: projectile,
        );
        if (target != null &&
            _distanceSquared(next, target.position) <= 49 &&
            !_lineBlocked(next, target.position)) {
          projectile.direction = _unit(target.position - next);
        } else {
          projectile.direction = projectile.direction * -1.0;
        }
        projectile.bounces--;
        break;
      }
      if (!projectile.boomerang && !canPierce) {
        _stopProjectile(projectile);
        return;
      }
    }
    // Resolve the contact at the current position once, but a shot that
    // cannot travel must not linger forever if it didn't hit anything.
    if (stalled) {
      projectile.remaining = 0;
    } else if (projectile.remaining <= 1e-9) {
      _stopProjectile(projectile);
    }
  }

  Point<double> projectileReturnTarget(LiteProjectile projectile) {
    if (projectile.ownerCanHeal) return position;
    final id = projectile.sourceCloneId;
    if (id != null) {
      for (final fighter in coopFighters) {
        if (fighter.id == id && fighter.hp > 0) return fighter.position;
      }
      for (final clone in clones) {
        if (clone.id == id && clone.hp > 0) return clone.position;
      }
    }
    return projectile.origin;
  }

  void _stopProjectile(LiteProjectile projectile) {
    if (projectile.kind == LiteProjectileKind.mud ||
        projectile.kind == LiteProjectileKind.glue) {
      this._leaveGroundShot(projectile);
    }
    if (projectile.kind == LiteProjectileKind.pattoFiamma) {
      _openBurst(
        projectile.position,
        1.72,
        projectile.damage * .72,
        projectile.sourceCloneId ?? 0,
        push: .57,
        hitElement: _LiteHitElement.magic,
      );
      _recordImpact(LiteImpactTarget.explosion, _nextId++, projectile.position);
    }
    if (projectile.kind == LiteProjectileKind.bomb) {
      _openBurst(
        projectile.position,
        2.65,
        projectile.damage,
        projectile.sourceCloneId ?? 0,
        push: .75,
      );
      if (_combatImpacts.length >= 32) _combatImpacts.removeAt(0);
      _combatImpacts.add(
        LiteCombatImpact(
          LiteImpactTarget.explosion,
          _nextId++,
          projectile.position,
          time,
        ),
      );
    }
    if (projectile.boomerang && !projectile.returning) {
      projectile.returning = true;
      projectile.remaining = 42;
      projectile.hit.clear();
      return;
    }
    projectile.remaining = 0;
  }

  void _breakObstacle(
    LiteObstacle obstacle,
    double damage,
    Point<double> source, {
    bool partyAttack = false,
    int? sourceCloneId,
  }) {
    if (!obstacle.breakable ||
        !obstacles.contains(obstacle) ||
        obstacle.mapShortcut && source.x <= obstacle.center.x + .2)
      return;
    obstacle.hp -= damage;
    if (obstacle.hp > 0) return;
    _destroyCover(obstacle);
    if (_tctMatch != null) {
      if (partyAttack) _tctCoverShards(obstacle.center, sourceCloneId);
      return;
    }
    if (obstacle.atriumBarrier || obstacle.amphoraObser != null) return;
    if (partyAttack &&
        !obstacle.mapShortcut &&
        !obstacle.secretGate &&
        !obstacle.solarGate) {
      final shards = _power(LitePowerUp.schegge);
      if (shards > 0) {
        _recordImpact(LiteImpactTarget.explosion, _nextId++, obstacle.center);
        for (final enemy in [...enemies]) {
          if (enemy.hp > 0 &&
              enemy.position.distanceTo(obstacle.center) <= 2.6 &&
              !_lineBlocked(obstacle.center, enemy.position)) {
            _hitEnemy(
              enemy,
              shards,
              ownerCanHeal: sourceCloneId == null,
              sourceCloneId: sourceCloneId,
              impactFrom: obstacle.center,
            );
          }
        }
      }
    }
    if (biome == LiteBiome.dungeon && !isFinalFloor) {
      final direction = _unit(source - obstacle.center);
      if (direction != const Point<double>(0, 0)) {
        projectiles.add(
          LiteProjectile(
            position: obstacle.center,
            direction: direction,
            speed: 6,
            remaining: 3.6,
            damage: 12,
            fromEnemy: true,
          ),
        );
      }
    }
  }

  void _destroyCover(LiteObstacle obstacle) {
    if (!obstacles.remove(obstacle)) return;
    if (_tctMatch != null) {
      _recordImpact(LiteImpactTarget.fissure, _nextId++, obstacle.center);
      return;
    }
    _encounterNoise(obstacle.center, 8);
    if (obstacle.amphoraObser case final amount?) {
      if (amount > 0) {
        loot.add(LiteLoot(obstacle.center, LiteLootKind.obser, amount));
      }
      if (obstacle.amphoraLunar) {
        loot.add(
          LiteLoot(
            obstacle.center,
            LiteLootKind.lunarSymbol,
            3,
            nonSolarOnly: true,
          ),
        );
      }
      _recordImpact(LiteImpactTarget.fissure, _nextId++, obstacle.center);
      return;
    }
    if (obstacle.atriumBarrier) {
      message = 'Barriera abbattuta · Passaggio diretto verso l’arena.';
      return;
    }
    if (obstacle.mapShortcut) {
      message = 'Scorciatoia aperta verso il bivio.';
      return;
    }
    if (obstacle.solarGate) {
      solarStairs = obstacle.center;
      achievements.add('scale-d-oro');
      _progressOptionalQuest('scale');
      message = 'Scale d’oro scoperte. Avvicinati e premi R a fine scontro.';
      return;
    }
    if (obstacle.secretGate) {
      achievements.add('sala-segreta-scoperta');
      if (!achievements.add(_secretRoomKey)) return;
      final mainRoom = !inActTwo && !inThirdAct && !inSecretAct;
      if (!_keepsAuthoredSecret) achievements.add(_addedSecretGateKey);
      message = _canonicalGoblinSecret
          ? 'Ingresso del Campo goblin scoperto. Raggiungi il sigillo a fine scontro.'
          : 'Sala segreta scoperta.';
      if (mainRoom && biome == LiteBiome.orea) {
        _discoverPet(LiteCompanion.orbietto, secretCachePosition);
      }
      loot.addAll([
        LiteLoot(
          secretCachePosition,
          LiteLootKind.obser,
          _legacyHasSecretRoom ? 20 : 16 + (_hiddenTreasureSeed % 9),
        ),
        LiteLoot(
          secretCachePosition + const Point(.62, 0),
          LiteLootKind.greenStone,
          1,
        ),
        LiteLoot(
          secretCachePosition - const Point(.62, 0),
          LiteLootKind.scroll,
          1,
          scroll: const [
            LiteScroll.braceErrante,
            LiteScroll.spaccaterra,
            LiteScroll.linfaVerde,
          ][_LiteRandom(seed ^ stage).nextInt(3)],
        ),
      ]);
      return;
    }
    loot.add(LiteLoot(obstacle.center, LiteLootKind.obser, 3));
    if (isVeyrthArena || isFinalFloor) _progressQuest(1);
  }

  bool _enemyIntangible(LiteEnemy enemy) =>
      _enemyIntangibility(enemy) != null;

  LiteEnemyIntangibility? _enemyIntangibility(LiteEnemy enemy) {
    if (_waitingAtChamberDoor(enemy))
      return LiteEnemyIntangibility.closedChamber;
    if (_openScenes.any((scene) => scene.enemyId == enemy.id))
      return LiteEnemyIntangibility.enemyOpen;
    if (enemy.clashRemaining > 0) return LiteEnemyIntangibility.clash;
    if (enemy.burrow?.exposed == false) return LiteEnemyIntangibility.burrow;
    if (enemy.kind == LiteEnemyKind.veyrth && !finalBossTangible)
      return LiteEnemyIntangibility.veyrthEchoes;
    if ((enemy.mirror?.intangible ?? 0) > 0)
      return LiteEnemyIntangibility.mirrorPhase;
    if ((enemy.mirror?.shadowVeilRemaining ?? 0) > 0)
      return LiteEnemyIntangibility.shadowVeil;
    return null;
  }

  void _recordIntangible(LiteEnemy enemy, LiteEnemyIntangibility reason) {
    _recordImpact(
      LiteImpactTarget.enemy,
      enemy.id,
      enemy.position,
      intangible: true,
      intangibility: reason,
      enemyKind: enemy.kind,
    );
  }

  void _recordImpact(
    LiteImpactTarget target,
    int id,
    Point<double> at, {
    double life = 0,
    double shield = 0,
    bool intangible = false,
    LiteEnemyIntangibility? intangibility,
    LiteEnemyKind? enemyKind,
    bool silent = false,
    LiteDamageElement? element,
  }) {
    if (life <= 0 &&
        shield <= 0 &&
        !intangible &&
        target != LiteImpactTarget.verdict &&
        target != LiteImpactTarget.clash &&
        target != LiteImpactTarget.materiaDodge &&
        target != LiteImpactTarget.bellResonance &&
        target != LiteImpactTarget.explosion) {
      return;
    }
    final mergeWindow = target == LiteImpactTarget.clash
        ? 0.0
        : intangible
        ? combatImpactDuration
        : .17;
    for (var i = _combatImpacts.length - 1; i >= 0; i--) {
      final earlier = _combatImpacts[i];
      if (time - earlier.time >= mergeWindow) break;
      if (earlier.target != target ||
          earlier._id != id ||
          earlier.intangible != intangible ||
          earlier.intangibility != intangibility ||
          earlier.silent != silent ||
          earlier.element != element) {
        continue;
      }
      if (!intangible) {
        _combatImpacts.removeAt(i);
        _combatImpacts.add(
          earlier
            ..position = at
            ..time = time
            ..life += life
            ..shield += shield,
        );
      }
      return;
    }
    if (_combatImpacts.length >= 32) _combatImpacts.removeAt(0);
    _combatImpacts.add(
      LiteCombatImpact(
        target,
        id,
        at,
        time,
        life: life,
        shield: shield,
        intangible: intangible,
        intangibility: intangibility,
        enemyKind: enemyKind,
        silent: silent,
        element: element,
      ),
    );
  }

  void _hitAlly(
    LiteClone clone,
    double damage, {
    int? hostileSourceId,
    bool banditShot = false,
    bool banditCollision = false,
    bool terrainImpact = false,
    _LiteBellStrike? bellStrike,
    List<LiteCondition> hitConditions = const [],
    LiteCondition? conditionPulse,
    LiteDamageElement? element,
  }) {
    final pulse = conditionPulse != null;
    final directLife = conditionPulse == LiteCondition.corrosione;
    if (inExplorationAtrium(clone.position)) return;
    if (!directLife) damage *= _floorDamageScale;
    if (clone is LiteCoopFighter) {
      if (clone.hp <= 0) {
        if (!clone.hired) {
          _damageGhost(damage, fighter: clone, hitConditions: hitConditions);
        }
        return;
      }
      if (clone.hero == LiteHero.assassino) {
        clone._assassinQuiet = _assassinQuietDelay;
      }
      final protected = directLife || terrainImpact
          ? clone._shadowProtection > 1e-9
          : clone.protected;
      if (openProtects(clone.id) || (protected && !banditCollision)) {
        return;
      }
      if (damage > 0 && !pulse) {
        _openAssassinBox(clone);
        if (!clone.hired) _cueCompanions(clone.id, hostileSourceId);
      }
      if (!directLife) {
        if (clone.supply.fed(LiteRestItem.crosta, stage)) damage *= .80;
        if (clone._night.solarMantle > 0) damage *= .55;
        damage *= 1 - relicProtection;
        if (clone.supply._treasureBuffs.has(LiteRareFloorBuff.difesa)) {
          damage *= .92;
        }
        if (clone.hero == LiteHero.cavaliereLunare &&
            clone.weapon.moveset == LiteWeapon.spadaScudo) {
          damage = max(1, damage - 2);
        }
      }
      if (!pulse && clone.blocking) {
        if (solarCampaign) _progressOptionalQuest('lunare');
        damage = clone._block.absorb(clone.weapon, damage);
        if (clone._block.brokenFor > 0) _breakFighterGuard(clone);
        _recoverTctFoodGuard(clone);
        if (damage <= 0) return;
      }
      final ward = directLife ? 0.0 : clone.supply._treasureBuffs.absorb(damage);
      final normalShield = directLife ? 0.0 : min(clone.shield, damage - ward);
      clone.shield -= normalShield;
      final absorbed = normalShield + ward;
      final life = min(clone.hp, damage - absorbed);
      clone.hp -= life;
      clone.conditions._onLandedHit(hitConditions, life, clone.hp);
      if (!pulse && life > 0 && clone.hp > 0) {
        _ringFighter(clone._night, clone.position, clone.id, bellStrike);
      }
      if (!pulse) {
        if (life > 0 || absorbed > 0) _shadowRays.remove((false, clone.id));
        if (life > 0 || absorbed > 0) {
          clone._protection = max(clone._protection, _postHitProtection(life > 0));
        }
        if (clone._rescue case final rescue?) {
          rescue.pause = rescueHitPause;
        }
      }
      final hitAt = clone.position;
      if (clone.hp <= 0 && !clone.hired && _defeatExpansionEntrant(clone)) {
        _recordImpact(
          LiteImpactTarget.ally,
          clone.id,
          hitAt,
          life: life,
          shield: absorbed,
          element: element,
        );
        return;
      }
      if (clone._mimic case final form? when clone.hp <= 0) {
        _revertMimic(form, clone);
      }
      if (!clone.hired && clone.hp <= 0) _emberRebirth(clone);
      if (_tctMatch != null && !clone.hired && clone.hp <= 0) {
        _consumeRevivalToken(clone);
      }
      if (_tctMatch == null &&
          !clone.hired &&
          clone.hp <= 0 &&
          !clone.supply.token) {
        _tryAnimalRebirth(clone);
      }
      if (clone.hp <= 0) {
        if (clone.hired) {
          clone.downRemaining = allyRescueWindow;
        } else if (_tctMatch == null) {
          _queueCoopRescue(clone);
          _requestBanditCapture(banditShot: banditShot);
        }
        clone._night.reset();
        clone._plagueFormRemaining = 0;
        endRescue(clone);
        clone
          .._windup = 0
          .._assassinSideBlade = 0
          .._strike = const Point(0, 0)
          .._dashRemaining = 0
          .._springPose = 0
          .._block.held = false
          ..firing = false
          ..movement = const Point(0, 0);
      }
      _recordImpact(
        LiteImpactTarget.ally,
        clone.id,
        clone.position,
        life: life,
        shield: absorbed,
        element: element,
      );
      if (!pulse && clone.hero == LiteHero.scostubandito && clone.hp > 0) {
        clone.shield = _banditGuard(
          clone._bandit,
          clone.position,
          clone.shield,
          normalShield,
          clone.level,
        );
      }
      return;
    }
    if (clone.hp <= 0 || clone.burrowing || clone.forgedProtected) return;
    final previousHp = clone.hp;
    final wardDamage = directLife ? 0.0 : min(clone.erratoWard, damage * .5);
    clone.erratoWard -= wardDamage;
    final carapace =
        !directLife &&
        clone.companion == LiteCompanion.armadilloCompagno && clone.swing > 0;
    final remaining = (damage - wardDamage) * (carapace ? .5 : 1);
    clone._takeDamage(pulse ? remaining : _guardCompanionDamage(clone, remaining));
    clone.conditions._onLandedHit(
      clone.forgedWeapon || clone.assassinDecoy ? const [] : hitConditions,
      previousHp - clone.hp, clone.hp,
    );
    if (clone.hp <= 0 && clone.companion == LiteCompanion.bunnys) {
      _bunnysPetDeathHeal(clone);
    }
    _recordImpact(
      LiteImpactTarget.ally,
      clone.id == 0 ? identityHashCode(clone) : clone.id,
      clone.position,
      life: previousHp - clone.hp,
      element: element,
    );
  }

  double _banditGuard(
    _LiteBanditSkills skills,
    Point<double> source,
    double remaining,
    double absorbed,
    int level,
  ) {
    if (absorbed <= 0) return remaining;
    if (remaining <= 0) {
      if (skills.shieldRecovered) return remaining;
      skills.shieldRecovered = true;
      message = 'Oh merda, escono dalle fottute pareti! · Scudo recuperato.';
      return 16 + 2.0 * (level - 1);
    }
    for (final enemy in enemies) {
      if (enemy.hp <= 0 ||
          _enemyIntangible(enemy) ||
          _distanceSquared(source, enemy.position) > 4 ||
          _lineBlocked(source, enemy.position))
        continue;
      _hitEnemy(enemy, 6, ownerCanHeal: false);
      if (enemy.hp > 0) {
        enemy.position = _moveEnemyFromImpact(
          enemy,
          _unit(enemy.position - source) * .8,
        );
      }
    }
    return remaining;
  }

  void _hitEnemy(
    LiteEnemy enemy,
    double amount, {
    bool ownerCanHeal = true,
    int? sourceCloneId,
    bool vampireStrike = true,
    int? lusierVolley,
    Point<double>? impactFrom,
    bool forceImpact = false,
    double launch = 0,
    bool spectralStrike = false,
    bool briganteBoost = true,
    List<LiteCondition> hitConditions = const [],
    LiteCondition? conditionPulse,
    _LiteHitElement hitElement = _LiteHitElement.physical,
    bool fromStareyes = false,
    bool targetedBoarBelly = false,
    bool possessionDamage = false,
    bool possessionDrain = false,
  }) {
    final pulse = conditionPulse != null;
    final directLife =
        possessionDamage || conditionPulse == LiteCondition.corrosione;
    final controller = ghostControllerOf(enemy);
    if (controller != null && !possessionDamage && !pulse) return;
    if (enemy.hp <= 0) return;
    if (!possessionDamage &&
        !pulse &&
        !_annexAllowsPartyHit(
          enemy,
          host: ownerCanHeal,
          sourceId: sourceCloneId,
        )) {
      return;
    }
    if (!possessionDamage &&
        (spectralStrike
            ? _waitingAtChamberDoor(enemy) ||
                  _openScenes.any((scene) => scene.enemyId == enemy.id) ||
                  enemy.burrow?.exposed == false
            : _enemyIntangible(enemy))) {
      return;
    }
    if (!possessionDamage &&
        pocketWatchActive &&
        enemies.contains(enemy) &&
        amount > 0 &&
        amount.isFinite) {
      _pocketWatch.hits.add(
        _LiteWatchHit.at(
          enemy.id,
          amount,
          ownerCanHeal,
          sourceCloneId,
          vampireStrike,
          lusierVolley ?? _activeLusierAttack,
          impactFrom,
          forceImpact,
          launch,
          spectralStrike,
          briganteBoost,
          hitConditions,
          hitElement,
          fromStareyes: fromStareyes,
          targetedBoarBelly: targetedBoarBelly,
        ),
      );
      return;
    }
    final vampire = sourceCloneId == null
        ? null
        : coopFighters
              .where((fighter) => fighter.id == sourceCloneId)
              .firstOrNull;
    final hasVampire =
        !spectralStrike &&
        vampireStrike &&
        (ownerCanHeal ? hero : vampire?.hero) == LiteHero.vampiro;
    final transformed = hasVampire && (vampire?._night ?? _night).sanguine > 0;
    if (transformed) amount *= 2;
    final mortal = spectralStrike
        ? null
        : (ownerCanHeal ? supply : vampire?.supply);
    if (mortal?._treasureBuffs.has(LiteRareFloorBuff.danno) == true) {
      amount *= 1.10;
    }
    if (mortal?.vampirePact == LiteVampirePact.ferocia) amount *= 1.60;
    if (briganteBoost && (mortal?._briganteOpen ?? 0) > 0) {
      amount *= LiteBrigante.damageBonus;
    }
    final mirror = enemy.mirror;
    final baseDefense = enemy.fordGuarding
        ? 3
        : enemy.kind.elite
        ? 2
        : mirror?.weapon.moveset == LiteWeapon.spadaScudo
        ? 1
        : 0;
    final defense =
        baseDefense +
        (baseDefense * enemy.golemLifeLossRatio).round() +
        (enemy.fayrekGuarding ? 2 : 0);
    var damage = pulse
        ? amount
        : max(1.0, amount * (1 + (spectralStrike ? 0 : relicDamage)) - defense);
    if (enemy.kind == LiteEnemyKind.megaPolloBionico) {
      damage *= _megaPolloDamageScale(enemy, hitElement, conditionPulse);
    }
    if (!pulse &&
        enemy.kind == LiteEnemyKind.aberrazioneSolare &&
        enemy.windup > .12) {
      damage *= .55;
    } else if (!pulse &&
        (enemy.kind == LiteEnemyKind.eliteLunare ||
            enemy.kind == LiteEnemyKind.custodeLunare) &&
        enemy.cooldown > .70 &&
        !enemy.attacking) {
      final target = enemy.attackTarget;
      final forward = target != null && target != enemy.position
          ? _unit(target - enemy.position)
          : enemy.guard?.facing ?? enemy.poseFacing.direction;
      final origin =
          impactFrom ??
          (ownerCanHeal
              ? position
              : vampire?.position ??
                    clones
                        .where((ally) => ally.id == sourceCloneId)
                        .firstOrNull
                        ?.position);
      if (origin != null) {
        final towardSource = _unit(origin - enemy.position);
        if (forward.x * towardSource.x + forward.y * towardSource.y > .56) {
          damage *= .60;
        }
      }
    }
    final striker = ownerCanHeal ? 0 : vampire?.id;
    final surprise =
        !spectralStrike &&
        amount > 0 &&
        striker != null &&
        _canSurpriseEnemy(enemy, striker);
    if (surprise) damage *= 5;
    if (!spectralStrike &&
        (ownerCanHeal ? hero : vampire?.hero) == LiteHero.lusierTre &&
        stage <= 6 &&
        !inActTwo &&
        !inThirdAct) {
      final salvo = lusierVolley ?? _activeLusierAttack;
      if (salvo != null && !enemy._lusierStrikes.add(salvo)) return;
      if (enemy._lusierStrikes.length > 24)
        enemy._lusierStrikes.remove(enemy._lusierStrikes.first);
      final hits = enemy.kind.boss
          ? 3
          : enemy.kind.elite || enemy.banditWarden
          ? 2
          : 1;
      damage = enemy.maxHp / hits + 1e-8;
    }
    var absorbed = 0.0;
    if (!directLife && enemy.erratoWard > 0) {
      absorbed = min(enemy.erratoWard, damage * .5);
      enemy.erratoWard -= absorbed;
      damage -= absorbed;
    }
    if (!directLife && mirror != null && mirror.shield > 0) {
      final mirrorAbsorbed = min(mirror.shield, damage);
      mirror.shield -= mirrorAbsorbed;
      absorbed += mirrorAbsorbed;
      damage -= mirrorAbsorbed;
    }
    if (hasVampire && damage + absorbed > 0 && enemy.hp > 0) {
      final force = (vampire?.level ?? level) >= 3 ? 6.0 : 3.0;
      if (this._ram(
        enemy,
        vampire?.position ?? position,
        transformed ? force * 2 : force,
      ))
        damage += 5;
    }
    if (!possessionDamage && !pulse && !surprise && enemy.blocking) {
      final incoming = damage;
      damage = enemy._activeGuard.absorb(enemy._guardWeapon, damage);
      // A real attack stopped by a guard still counts for Nature's memory.
      // Only Life loss causes fear or enables Gambio's defensive shove.
      if (incoming > 0 && damage <= 0 &&
          (ownerCanHeal || vampire != null) && _isFaunaCreature(enemy)) {
        _noteFaunaProvocation(vampire);
      }
      if (enemy._activeGuard.brokenFor > 0) {
        enemy.windup = 0;
        enemy.chamberWarning = null;
        enemy.preparingBeam = false;
        enemy.archonAttack = null;
        enemy._megaPolloCue = null;
        enemy._scientistCue = null;
        mirror?.chargingVerdict = false;
        _cancelFaunaStrike(enemy);
      }
      if (damage <= 0 && absorbed <= 0) return;
    }
    if (!directLife && enemy.lapyguardShield > 0) {
      final normalShield = enemy._absorbLapyguard(damage);
      absorbed += normalShield;
      damage -= normalShield;
    }
    if (!directLife && enemy._bossShield > 0) {
      final bossShield = min(enemy._bossShield, damage);
      enemy._bossShield -= bossShield;
      absorbed += bossShield;
      damage -= bossShield;
    }
    final coreMax = enemy.boarCoreMaximumLife;
    if (targetedBoarBelly && !pulse && !spectralStrike) {
      damage = enemy._damageBoarBelly(damage);
    }
    final coreOpened = coreMax == null && enemy.boarCoreMaximumLife != null;
    if (possessionDamage) damage = amount;
    final lifeLost = min(enemy.hp, damage);
    final possession = controller == null ? null : _ghostPossessions[controller];
    if (possession != null && !possessionDrain) {
      possession.lifeLostToHits = min(
        enemy.maxHp,
        possession.lifeLostToHits + lifeLost,
      );
    }
    if (enemy.kind == LiteEnemyKind.golemCarne && lifeLost > 0) {
      // Max Life already includes spawn and encounter adjustments. Healing
      // changes current Life but leaves the sum of effective hits intact.
      final fight = enemy._golemFight;
      enemy._golemFight = (
        lifeLost: (fight?.lifeLost ?? 0) + lifeLost,
        maximumLife: fight?.maximumLife ?? enemy.maxHp,
      );
    }
    if (lifeLost > 0) _interruptPatalpaMeal(enemy);
    enemy.hp = max(0, enemy.hp - damage);
    if (enemy.kind == LiteEnemyKind.megaPolloBionico) {
      _checkMegaPolloBreach(enemy);
    }
    _applyEnemyHitConditions(enemy, hitConditions, lifeLost);
    if (lifeLost + absorbed > 0 && enemy._coopImpostor != null) {
      enemy._coopImpostor!.unveiled = true;
    }
    if (striker != null && !spectralStrike && lifeLost + absorbed > 0) {
      if (enemy.guard != null) enemy._surpriseSpent.add(striker);
    }
    // Player-owned attacks can end this protection. Allies and summons cannot.
    if (ownerCanHeal && (lifeLost > 0 || absorbed > 0)) {
      _hitProtectionRemaining = 0;
    }
    LiteCoopFighter? attacker;
    if (sourceCloneId != null) {
      for (final fighter in coopFighters) {
        if (fighter.id == sourceCloneId) {
          attacker = fighter;
          if (lifeLost > 0 || absorbed > 0) fighter._protection = 0;
          break;
        }
      }
    }
    if (!pulse && !spectralStrike && lifeLost + absorbed > 0) {
      final owner = ownerCanHeal ? 0 : attacker?.id;
      if (owner != null) _cueCompanions(owner, enemy.id);
    }
    if (!pulse && !spectralStrike && lifeLost > 0) {
      _ringEnemy(enemy, attacker, hostOwner: ownerCanHeal);
    }
    if (!pulse &&
        !spectralStrike &&
        lifeLost + absorbed > 0 &&
        enemy.hp > 0 &&
        (ownerCanHeal || attacker != null) &&
        _frozenTearEquipped(attacker)) {
      enemy._addFrozenTear(time);
    }
    final plagueSource = spectralStrike
        ? null
        : attacker?.hero == LiteHero.curatorePeste && attacker!.plagueForm
        ? attacker.position
        : ownerCanHeal && hero == LiteHero.curatorePeste && plagueForm
        ? position
        : null;
    if (plagueSource != null && enemy.hp > 0 && lifeLost + absorbed > 0) {
      final grade = attacker?.openGrade ?? openGrade;
      enemy.position = _move(
        enemy.position,
        _unit(enemy.position - plagueSource) * (1.8 + .5 * grade),
        enemy.radius,
      );
    }
    final silent =
        !pulse &&
        enemy.guard != null &&
        lifeLost + absorbed > 0 &&
        _encounterImpact(
          enemy,
          impactFrom ??
              attacker?.position ??
              (ownerCanHeal ? position : enemy.position),
          forceImpact && (ownerCanHeal || attacker != null),
          ownerCanHeal
              ? _walking
              : attacker?._slow == true && attacker!._dashRemaining <= 0,
          finisherAccount:
              attacker?.account ??
              (ownerCanHeal ? _LiteAssassinStealth.host : null),
        );
    if (surprise && !silent) message = 'Colpo di sorpresa ×5.';
    if (coreOpened) message = 'Nucleo del Cinghiale esposto.';
    _recordImpact(
      LiteImpactTarget.enemy,
      enemy.id,
      enemy.position,
      life: lifeLost,
      shield: absorbed,
      enemyKind: enemy.kind,
      silent: silent,
    );
    enemy.hitFlash = .14;
    if (!inSecretAct && enemy.kind == LiteEnemyKind.arconte)
      _checkArchonBreach(enemy);
    if (controller != null && enemy.hp <= 0) {
      _finishPossessionFromBodyDefeat(controller);
    }
    if (enemy.kind == LiteEnemyKind.aerovyr &&
        enemy.hp <= 0 &&
        !enemy._stormRevived) {
      _reviveAerovyr(enemy);
      return;
    }
    final propulsion =
        vampireStrike &&
            !hasVampire &&
            mortal?.reysercthMod == LiteReysercthMod.propulsore
        ? LiteReysercthMod.push
        : 0.0;
    final shove = max(launch, propulsion);
    if (enemy.hp > 0 && shove > 0 && lifeLost + absorbed > 0) {
      _ram(
        enemy,
        impactFrom ?? attacker?.position ?? position,
        shove,
        breakCover: launch > 0,
      );
      if (launch > 0) enemy.stunned = max(enemy.stunned, .55);
    }
    if (enemy._upgradedFayrek && lifeLost > 0 && !pulse && controller == null) {
      _fayrekDashAfterHit(enemy, impactFrom ?? attacker?.position ?? position);
    }
    if (enemy.hp <= 0) {
      if (!enemy._rushReinforcement) _recordGhostVictory(enemy);
      final rushEnemy = _rushBossFor(enemy) != null || enemy._rushReinforcement;
      if (!rushEnemy &&
          !spectralStrike &&
          (ownerCanHeal || attacker != null)) {
        _claimCapturedEnemy(enemy, attacker);
      }
      if (isFloorMimic(enemy)) {
        final companionOwner = sourceCloneId == null
            ? null
            : clones
                  .where((ally) => ally.id == sourceCloneId)
                  .firstOrNull
                  ?.ownerId;
        _defeatFloorMimic(
          enemy,
          attacker ?? _coopFighterById(companionOwner ?? 0),
        );
        return;
      }
      final origin = impactFrom ?? attacker?.position ?? position;
      final direction = _unit(enemy.position - origin);
      final travel = silent || enemy.kind.echo
          ? .55
          : enemy.kind.boss
          ? .81
          : launch > 0
          ? launch
          : forceImpact
          ? 3.5
          : 2.25;
      // Use the same bounded collision sweep as a live knockback.
      final body = LiteEnemy(enemy.id, enemy.kind, enemy.position, 1);
      if (direction.magnitude > 0)
        _ram(body, origin, travel, breakCover: false);
      final endpoint = body.position;
      if (_combatImpacts.length >= 32) _combatImpacts.removeAt(0);
      _combatImpacts.add(
        LiteCombatImpact(
          LiteImpactTarget.defeat,
          enemy.id,
          enemy.position,
          time,
          end: endpoint,
          enemyKind: enemy.kind,
          silent: silent,
          mirror: enemy.mirror,
          livery: enemy.livery,
          errato: enemy.errato,
          secretId: secretEnemyId(enemy),
        ),
      );
      if (rushEnemy) {
        if (enemy.kind == LiteEnemyKind.veyrth) _stopVeyrthBeam(enemy);
        if (enemy.kind == LiteEnemyKind.baghest) _redGrips.clear();
        return;
      }
      if (_resolveThirdSideGuard(enemy)) return;
    }
    if (_isFaunaCreature(enemy)) {
      if (lifeLost > 0 && (ownerCanHeal || attacker != null)) {
        _noteFaunaHit(enemy, attacker, direct: !pulse);
      }
      if (enemy.hp <= 0 && (ownerCanHeal || attacker != null)) {
        achievements.add('fauna-abbattuta-${enemy.kind.name}');
        if (enemy.kind.armoredArmadillo) {
          _frontierDefeat(enemy.kind, attacker, sourceCloneId, ownerCanHeal);
        }
      }
      return;
    }
    if (enemy.hp > 0 || _recordPosteaGuardDefeat(enemy)) return;
    _recordFloorWingDefeat(enemy);
    _rememberEnemyDefeat(
      enemy,
      striker,
      surprise || silent,
      impactFrom ?? attacker?.position ?? position,
    );
    final lootSite = _patrolDefeatLootSite(enemy);
    if (isCoopImpostor(enemy)) {
      loot.add(LiteLoot(lootSite, LiteLootKind.obser, 12));
      return;
    }
    _banditEscapeDefeat(enemy);
    if (inBanditEscape && !enemy.banditWarden) return;
    if (enemy.pupParent case final parentId?) {
      final parent = enemies.where((foe) => foe.id == parentId).firstOrNull;
      if (parent != null &&
          parent.hp > 0 &&
          parent.kind == LiteEnemyKind.divoramitu) {
        parent.defeatedPups = min(2, parent.defeatedPups + 1);
        message = 'Divoramitù accelera · +0,3 velocità.';
      }
      return;
    }
    if (enemy.kind == LiteEnemyKind.divoramitu) {
      for (final pup in enemies.where((foe) => foe.pupParent == enemy.id)) {
        pup.hp = 0;
      }
    }
    if (!ownerCanHeal && attacker == null && sourceCloneId != null) {
      final skeleton = clones
          .where(
            (ally) =>
                ally.id == sourceCloneId &&
                (ally.companion?.isSkeleton ?? false),
          )
          .firstOrNull;
      if (skeleton != null) {
        if (skeleton.ownerId == 0) {
          _plagueKill(null);
        } else {
          final owner = coopFighters
              .where((fighter) => fighter.id == skeleton.ownerId)
              .firstOrNull;
          if (owner != null) _plagueKill(owner);
        }
      }
    } else if (ownerCanHeal || attacker != null) {
      _plagueKill(attacker);
      if (mortal?.vampirePact == LiteVampirePact.fame && !enemy.kind.echo) {
        _healFighter((attacker?.maxHp ?? maxHp) * .12, attacker);
      }
    }
    final kind = enemy.kind;
    if (kind == LiteEnemyKind.scienziatoPazzo) {
      if (!achievements.add(LitePosteaScientist.defeatKey)) return;
      if (posteaOrganizationDiscovered) {
        _awardCombatZoneDust('postea-laboratory');
      }
      _creditRaysertchDiscount(attacker, hostFinisher: ownerCanHeal);
    }
    _recordBossDefeat(enemy);
    if (kind == LiteEnemyKind.megaPolloBionico) {
      if (isMegaPolloInDen(enemy)) _awardCombatZoneDust('postea-den');
      achievements.add(LiteMegaPolloCombat.defeatKey);
    }
    _recordBanditHunt(kind, attacker, ownerCanHeal);
    if (kind == LiteEnemyKind.bunnys) _bunnysDeathHeal(enemy);
    if (kind == LiteEnemyKind.baghest) _redGrips.clear();
    if (!kind.echo &&
        (attacker?.hero == LiteHero.cavaliereLunare ||
            ownerCanHeal && hero == LiteHero.cavaliereLunare ||
            clones.any(
              (clone) =>
                  clone.id == sourceCloneId &&
                  (clone.companion == LiteCompanion.guardiaLunare ||
                      clone.companion == LiteCompanion.guardianoLunare),
            ))) {
      final roll = _LiteRandom(seed ^ enemy.id * 172479 ^ stage * 30179)
        ..nextDouble()
        ..nextDouble();
      if (roll.nextInt(100) < lunarDropChance(kind)) {
        loot.add(LiteLoot(lootSite, LiteLootKind.lunarSymbol, 3));
      }
    }
    if (kind.echo) {
      if (kind == LiteEnemyKind.minionVeyrth &&
          isVeyrthArena &&
          !bossRushActive) {
        _progressQuest(0);
      }
      return;
    }
    if (enemy._floorOpeningEnemy) _progressQuest(0);
    final greenDrop = _LiteRandom(seed ^ (stage + 1) * 17401 ^ enemy.id * 977)
        .nextInt(100);
    if (greenDrop < 20) {
      loot.add(
        LiteLoot(
          lootSite,
          greenDrop < 2
              ? LiteLootKind.refinedGreenGem
              : LiteLootKind.greenStone,
          1,
        ),
      );
    }
    loot.add(
      LiteLoot(
        lootSite,
        LiteLootKind.obser,
        kind.boss
            ? 15
            : kind.elite
            ? 9
            : 3,
      ),
    );
    _dropWeapon(kind, lootSite);
    _frontierDefeat(kind, attacker, sourceCloneId, ownerCanHeal);
    if (enemy.kind == LiteEnemyKind.ragnoSaldatore && _rng.nextInt(20) == 19) {
      loot.add(
        LiteLoot(
          lootSite,
          LiteLootKind.scroll,
          1,
          scroll: LiteScroll.raggioAlPlasma,
        ),
      );
    }
    if (kind == LiteEnemyKind.slime) slimeKills = min(10, slimeKills + 1);
    if (kind == LiteEnemyKind.goblinColla)
      achievements.add(LiteCompanion.goblinColla.unlockKey);
    if (kind == LiteEnemyKind.reGoblin) {
      achievements.add(heroUnlockKey(LiteHero.reGoblin));
      obser += 30;
      message = 'Re Goblin sbloccato.';
      return;
    }
    if (this.goblinCamp &&
        (kind == LiteEnemyKind.goblinFango ||
            kind == LiteEnemyKind.goblinColtello ||
            kind == LiteEnemyKind.goblinColla)) {
      loot.add(LiteLoot(lootSite, LiteLootKind.obser, 2));
      return;
    }
    if (kind.boss) {
      if (kind.playableBoss case final unlocked?) {
        achievements.add(heroUnlockKey(unlocked));
      }
      spentOculum += 5;
      crystals++;
      bossCrystalGrades.add(1 + _rng.nextInt(3));
      if (kind == LiteEnemyKind.veyrth) _stopVeyrthBeam(enemy);
      if (kind == LiteEnemyKind.arconte ||
          kind == LiteEnemyKind.veyrth && isFinalFloor) {
        _finalBossDefeated = true;
      }
      if (!_inCyclicBaseArena &&
          kind != LiteEnemyKind.scienziatoPazzo &&
          !isMegaPolloInDen(enemy)) {
        _progressQuest(2);
      }
    } else if (kind.elite) {
      eliteDefeated = true;
      spentOculum += 3;
      if (!_inCyclicBaseArena) _progressQuest(2);
    } else {
      spentOculum++;
      if (quests.firstOrNull?.current == 0 ||
          _rng.nextDouble() < (hero == LiteHero.evasore ? .60 : .30)) {
        final type = switch (kind) {
          LiteEnemyKind.rasvyr => LiteScroll.spaccaterra,
          LiteEnemyKind.orbryx => LiteScroll.linfaVerde,
          LiteEnemyKind.scostubandito
              when _LiteRandom(seed ^ enemy.id * 1021).nextInt(5) == 0 =>
            LiteScroll.braceErrante,
          _ => LiteScroll.ordinary[_rng.nextInt(LiteScroll.ordinary.length)],
        };
        loot.add(
          LiteLoot(lootSite, LiteLootKind.scroll, 1, scroll: type),
        );
      }
      if (_dropsGenericRecovery(enemy)) {
        loot.add(LiteLoot(lootSite, LiteLootKind.healing, 10));
      }
      if (!_inCyclicBaseArena &&
          !isFloorWingEnemy(enemy) &&
          !_isAnnexArenaEnemy(enemy)) {
        _progressQuest(0);
      }
    }
    if (!dead &&
        ownerCanHeal &&
        hero == LiteHero.evasore &&
        _rng.nextDouble() < healChance) {
      _healFighter(maxHp * healFraction);
    }
    final experience = bossRushActive
        ? 0
        : kind.boss
        ? 75
        : kind.elite
        ? 45
        : 16 + stage;
    exp += experience;
    for (final fighter in coopFighters) {
      _grantCoopExperience(fighter, experience);
    }
    if (attacker?.hero == LiteHero.evasore &&
        attacker!.hp > 0 &&
        _rng.nextDouble() < healChance) {
      _healFighter(attacker.maxHp * healFraction, attacker);
    }
    while (exp >= level * 45) {
      exp -= level * 45;
      level++;
      if (hp <= 0) {
        message = 'Livello $level · In attesa di rianimazione.';
      } else {
        _recoverAfterLevelUp();
        message = 'Livello $level · +25% Vita massima e Oculum ripristinato.';
      }
    }
    if (kind == LiteEnemyKind.rasvyr) {
      final next = achievements.contains('rasvyr-2')
          ? 3
          : achievements.contains('rasvyr-1')
          ? 2
          : 1;
      achievements.add('rasvyr-$next');
      if (next == 3) _discoverPet(LiteCompanion.piccolaMarea, position);
    }
    _recruitCompanion(kind);
  }

  void _plagueKill(LiteCoopFighter? fighter) {
    if ((fighter?.hero ?? hero) != LiteHero.curatorePeste ||
        (fighter?.hp ?? hp) <= 0)
      return;
    if (fighter == null) {
      _healFighter(maxHp * .08);
      _block.recover(weapon);
    } else {
      _healFighter(fighter.maxHp * .08, fighter);
      fighter._block.recover(fighter.weapon);
    }
  }

  void _recruitCompanion(LiteEnemyKind defeated) {
    final companion = LiteCompanion.unlockedBy(defeated);
    if (companion != null) _discoverPet(companion, position);
  }

  Set<LiteCompanion> get discoveredPets => {
    for (final pet in LiteCompanion.values)
      if (pet.discovery != null && achievements.contains(pet.unlockKey)) pet,
  };

  void _discoverPet(
    LiteCompanion companion,
    Point<double> near, {
    LiteCoopFighter? fighter,
  }) {
    if (!achievements.add(companion.unlockKey)) return;
    if (tradablePets(fighter).any((ally) => ally.companion == companion))
      return;
    _bringPet(companion, near: near, fighter: fighter);
    message = '${companion.label} si unisce al gruppo.';
  }

  static int lunarDropChance(LiteEnemyKind kind) => kind.boss
      ? 12
      : kind.elite
      ? 6
      : kind.echo
      ? 0
      : 1;

  static LiteWeapon? bossWeapon(LiteEnemyKind kind) => switch (kind) {
    LiteEnemyKind.luce => LiteWeapon.piccaOssidiana,
    LiteEnemyKind.ombra => LiteWeapon.balestraRunica,
    _ => null,
  };

  void _dropWeapon(LiteEnemyKind kind, Point<double> at) {
    final item = switch (kind) {
      LiteEnemyKind.gablyn => LiteWeapon.beccoCaverna,
      LiteEnemyKind.funerys => LiteWeapon.falceFunerys,
      LiteEnemyKind.ragnoSaldatore when biome == LiteBiome.postea =>
        LiteWeapon.carabinaImpulsi,
      LiteEnemyKind.dronePostea when biome == LiteBiome.postea =>
        LiteWeapon.doppieLame,
      LiteEnemyKind.miruscyrus when biome == LiteBiome.postea =>
        LiteWeapon.falceRunica,
      _ => bossWeapon(kind),
    };
    if (item == null ||
        (ownedWeapons.contains(item) &&
            (_tctMatch != null ||
                coopFighters.every(
                  (fighter) => fighter.ownedWeapons.contains(item),
                ))) ||
        loot.any((drop) => drop.weapon == item)) {
      return;
    }
    loot.add(LiteLoot(at, LiteLootKind.weapon, 1, weapon: item));
  }

  void _damagePlayer(
    double damage, {
    int? hostileSourceId,
    bool banditShot = false,
    bool banditCollision = false,
    bool terrainImpact = false,
    _LiteBellStrike? bellStrike,
    List<LiteCondition> hitConditions = const [],
    LiteCondition? conditionPulse,
    LiteDamageElement? element,
  }) {
    final pulse = conditionPulse != null;
    final directLife = conditionPulse == LiteCondition.corrosione;
    if (finished || inExplorationAtrium(position)) return;
    if (hostDown) {
      _damageGhost(damage, hitConditions: hitConditions);
      return;
    }
    if (hero == LiteHero.assassino) _assassinQuiet = _assassinQuietDelay;
    final protected = directLife || terrainImpact
        ? intangible || openProtects(0)
        : invulnerable;
    if (protected && !banditCollision) return;
    if (damage > 0 && !pulse) {
      _openAssassinBox();
      _cueCompanions(0, hostileSourceId);
    }
    var remaining = damage;
    if (!directLife) {
      if (supply.fed(LiteRestItem.crosta, stage)) damage *= .80;
      if (_night.solarMantle > 0) damage *= .55;
      damage *= 1 - relicProtection;
      if (supply._treasureBuffs.has(LiteRareFloorBuff.difesa)) damage *= .92;
      remaining = max(
        1.0,
        damage * _floorDamageScale -
            (weapon.moveset == LiteWeapon.spadaScudo
                ? (hero == LiteHero.cavaliereLunare ? 2 : 1)
                : 0),
      );
    }
    if (!pulse && blocking) {
      if (solarCampaign) _progressOptionalQuest('lunare');
      remaining = _block.absorb(weapon, remaining);
      if (_block.brokenFor > 0) _breakFighterGuard();
      _recoverTctFoodGuard();
      if (remaining <= 0) return;
    }
    final ward = directLife ? 0.0 : supply._treasureBuffs.absorb(remaining);
    final normalShield = directLife ? 0.0 : min(shield, remaining - ward);
    shield -= normalShield;
    final absorbed = normalShield + ward;
    remaining -= absorbed;
    final previousHp = hp;
    hp = max(0, hp - remaining);
    if (!pulse && (remaining > 0 || absorbed > 0))
      _shadowRays.remove((false, 0));
    final formBroken = hp == 0 && _mimic != null;
    final collapsed = formBroken ? _mimic! : null;
    final lifeLost = max(0.0, previousHp - hp);
    conditions._onLandedHit(hitConditions, lifeLost, hp);
    if (!pulse && lifeLost > 0 && hp > 0) {
      _ringFighter(_night, position, 0, bellStrike);
    }
    _recordImpact(
      LiteImpactTarget.player,
      0,
      position,
      life: lifeLost,
      shield: absorbed,
      element: element,
    );
    if (!pulse && (lifeLost > 0 || absorbed > 0)) {
      _hitProtectionRemaining = max(
        _hitProtectionRemaining,
        _postHitProtection(lifeLost > 0),
      );
      if (_rescue case final rescue?) rescue.pause = rescueHitPause;
    }
    if (!pulse && hero == LiteHero.scostubandito && hp > 0) {
      shield = _banditGuard(_bandit, position, shield, normalShield, level);
    }
    if (hp <= 0 && _defeatExpansionEntrant()) return;
    if (collapsed != null) {
      _revertMimic(collapsed, null);
      return;
    }
    if (hp <= 0) {
      _night.reset();
      _plagueFormRemaining = 0;
    }
    if (remaining <= 0) return;
    if (remaining < previousHp) return;
    if (_emberRebirth()) return;
    if (_tctMatch != null) {
      if (_consumeRevivalToken()) return;
      _block.held = false;
      setAttackHeld(false);
      return;
    }
    if (playerCount == 1 && _consumeRevivalToken()) return;
    if (playerCount > 1 && supply.token) {
      _leaveHostDown();
      return;
    }
    if (_tryAnimalRebirth()) {
      return;
    } else if (livesRemaining > 0) {
      livesRemaining--;
      _block.held = false;
      endRescue();
      hp = maxHp;
      oculum = maxOculum;
      position = usesSuspendedFloor ? _floorSpawn : _spawn;
      if (usesSuspendedFloor) {
        _dashLandings.remove(0);
        _freeDashOrigins.remove(0);
        _burstTime = 0;
      }
      _invulnerability = 1.25;
      message = 'Rinascita. Ne restano $livesRemaining.';
      return;
    } else {
      if (_requestBanditCapture(banditShot: banditShot)) return;
      if (_partyHasPendingRevivalToken ||
          coopFighters.any(canActAsFighter)) {
        _leaveHostDown();
        return;
      }
      message = 'La run si è conclusa al piano $stage.';
    }
    dead = true;
    achievements.add('prima-run-conclusa');
  }

  double _reachableLootDistanceSquared(Point<double> from, LiteLoot item) {
    final distance = _distanceSquared(from, item.position);
    if (distance > _square(_pickupRadius) || _lineBlocked(from, item.position)) {
      return double.infinity;
    }
    return distance;
  }

  void _collectLoot(double seconds) {
    const radiusSquared = _pickupRadius * _pickupRadius;
    var remaining = 0;
    for (var i = 0; i < loot.length; i++) {
      final item = loot[i];
      if (item.kind == LiteLootKind.obser) {
        if (!_collectObser(item, seconds)) loot[remaining++] = item;
        continue;
      }
      if (playerCount > 1 &&
          tctMatch == null &&
          (item.kind == LiteLootKind.weapon ||
              item.kind == LiteLootKind.scroll ||
              item.kind == LiteLootKind.lunarSymbol)) {
        if (!_collectCoopInventoryLoot(item)) loot[remaining++] = item;
        continue;
      }
      final needsNonSolar =
          item.kind == LiteLootKind.lunarSymbol && item.nonSolarOnly;
      final myDistance = !canActAsFighter() || needsNonSolar && hero.solar
          ? double.infinity
          : _reachableLootDistanceSquared(position, item);
      final healing =
          item.kind == LiteLootKind.healing ||
          item.kind == LiteLootKind.greenStone ||
          item.kind == LiteLootKind.refinedGreenGem;
      if (healing || item.kind == LiteLootKind.lunarSymbol) {
        LiteCoopFighter? guest;
        var nearest = myDistance;
        for (final fighter in coopFighters) {
          if (!fighter.connected ||
              !canActAsFighter(fighter) ||
              needsNonSolar && fighter.hero.solar) {
            continue;
          }
          final distance = _reachableLootDistanceSquared(
            fighter.position,
            item,
          );
          if (distance <= radiusSquared && distance < nearest) {
            nearest = distance;
            guest = fighter;
          }
        }
        if (guest != null || myDistance <= radiusSquared) {
          if (healing) {
            _collectHealing(item, guest);
          } else {
            (guest?.supply ?? supply).lunarPieces += item.amount;
            message = 'Simbolo della Luna · tre frammenti da 60 Obser.';
          }
          continue;
        }
      }
      if (myDistance > radiusSquared) {
        if (remaining != i) loot[remaining] = item;
        remaining++;
        continue;
      }
      switch (item.kind) {
        case LiteLootKind.scroll:
          scrolls[(item.scroll ?? LiteScroll.dardo).index] += item.amount;
        case LiteLootKind.obser ||
            LiteLootKind.healing ||
            LiteLootKind.greenStone ||
            LiteLootKind.refinedGreenGem ||
            LiteLootKind.lunarSymbol:
          break; // Healing is awarded to the nearest living fighter above.
        case LiteLootKind.weapon:
          final itemWeapon = item.weapon;
          if (itemWeapon != null && !ownedWeapons.contains(itemWeapon)) {
            ownedWeapons.add(itemWeapon);
            message = '${itemWeapon.label} aggiunta all’equipaggiamento.';
          }
      }
    }
    if (remaining < loot.length) loot.removeRange(remaining, loot.length);
  }

  bool _collectCoopInventoryLoot(LiteLoot loot) {
    final scroll = loot.kind == LiteLootKind.scroll
        ? loot.scroll ?? LiteScroll.dardo
        : null;
    final blade = loot.weapon;
    final lunar = loot.kind == LiteLootKind.lunarSymbol;
    final item = lunar
        ? LiteInventoryItem._forLunarFragments(loot.amount)
        : scroll != null
        ? LiteInventoryItem._forScroll(scroll, loot.amount)
        : blade != null
        ? LiteInventoryItem.forWeapon(blade)
        : null;
    if (item == null) return true;

    _LiteInventoryArrival? recipient;
    var closest = double.infinity;
    void consider(LiteCoopFighter? fighter) {
      final at = fighter?.position ?? position;
      final distance = _reachableLootDistanceSquared(at, loot);
      if (distance >= closest) {
        return;
      }
      if (lunar) {
        if (fighter?.connected == false ||
            !canActAsFighter(fighter) ||
            loot.nonSolarOnly && (fighter?.hero ?? hero).solar ||
            !_canReceiveLunarFragments(loot.amount, fighter)) {
          return;
        }
      } else if (!_canMoveInventoryDrop(fighter)) {
        return;
      }
      if (scroll != null &&
          !_canReceiveInventoryScroll(scroll, loot.amount, fighter)) {
        return;
      }
      if (_inventoryItemArrival(item, fighter) case final arrival?) {
        closest = distance;
        recipient = arrival;
      }
    }

    consider(null);
    for (final fighter in coopFighters) {
      consider(fighter);
    }
    final arrival = recipient;
    if (arrival == null) return false;
    final fighter = arrival.fighter;
    if (scroll != null) {
      if (fighter == null) {
        scrolls[scroll.index] += loot.amount;
      } else {
        fighter.supply.scrolls[scroll] =
            _inventoryScrollCount(scroll, fighter) + loot.amount;
      }
    } else if (lunar) {
      (fighter?.supply ?? supply).lunarPieces += loot.amount;
      message = 'Simbolo della Luna · tre frammenti da 60 Obser.';
    } else if (blade != null) {
      _giveDroppedWeapon(blade, 0, 0, fighter);
      message = fighter == null
          ? '${blade.label} aggiunta all’equipaggiamento.'
          : '${fighter.name} ha raccolto ${blade.label}.';
    }
    _rememberInventoryArrival(arrival);
    return true;
  }

  bool _collectObser(LiteLoot item, double seconds) {
    Point<double>? target;
    var best = double.infinity;
    void consider(Point<double> at, double radius) {
      final distance = _distanceSquared(item.position, at);
      if (distance > _square(radius) ||
          distance >= best ||
          _lineBlocked(item.position, at)) {
        return;
      }
      best = distance;
      target = at;
    }

    if (canActAsFighter()) consider(position, obserPullRadius());
    for (final fighter in coopFighters) {
      if (fighter.connected && canActAsFighter(fighter)) {
        consider(fighter.position, obserPullRadius(fighter));
      }
    }
    final near = target;
    if (near == null) return false;
    final distance = sqrt(best);
    final step = _obserPullSpeed * seconds;
    if (distance > _pickupRadius + step) {
      item.position += (near - item.position) * (step / distance);
      return false;
    }
    _awardPartyObser(item.amount);
    // In the boss arenas this slot tracks broken cover, not its coins.
    if (quests.length > 1 && quests[1].id.endsWith(':bottino')) {
      _progressQuest(1);
    }
    return true;
  }

  bool _dropsGenericRecovery(LiteEnemy enemy) {
    if (_tctMatch != null) return hp < maxHp * .42 && _rng.nextDouble() < .25;

    bool critical(LiteCoopFighter? fighter) {
      final body = _controlledGhostBody(fighter?.id ?? 0);
      final life = body?.hp ?? fighter?.hp ?? hp;
      final maximum = body?.maxHp ?? fighter?.maxHp ?? maxHp;
      return life > 0 && life < maximum * .42;
    }

    // Preserve the legacy RNG draw where it existed. A separate, scoped roll
    // prevents a wounded guest from changing weapon drops or future rooms.
    final roll = hp < maxHp * .42 ? _rng.nextDouble() : null;
    if (!critical(null) &&
        !coopFighters.any((fighter) => fighter.connected && critical(fighter))) {
      return false;
    }
    final recoveryRoll = roll ??
        _LiteRandom(seed ^ (stage + 1) * 48611 ^ enemy.id * 7919 ^ 0x3bb0d)
            .nextDouble();
    return recoveryRoll < difficulty._genericRecovery.dropChance;
  }

  void _collectHealing(LiteLoot item, LiteCoopFighter? fighter) {
    final floor = inThirdAct ? finalStage + 1 + thirdRoom : stage;
    final normalLife = normalLifeAtFloor(floor);
    final refined = item.kind == LiteLootKind.refinedGreenGem;
    final amount = switch (item.kind) {
      LiteLootKind.greenStone => normalLife * .20,
      LiteLootKind.refinedGreenGem => normalLife,
      _ => item.amount * (_tctMatch == null ? difficulty._genericRecovery.dropScale : 1.0),
    };
    _healFighter(amount, fighter);
    if (fighter == null) {
      _block.recover(weapon);
      if (refined) {
        oculum = maxOculum;
        message =
            'Vitalium Ridefinito · Fino a ${amount.round()} Vita e Oculum al massimo.';
      } else if (item.kind == LiteLootKind.greenStone) {
        message = 'Vitalium Grezzo · Fino a ${amount.round()} Vita.';
      }
    } else {
      fighter._block.recover(fighter.weapon);
      if (refined) fighter.oculum = fighter.maxOculum;
    }
  }

  void _progressOptionalQuest(String prefix) {
    final quest = _optionalMissions
        .where((item) => item.id.startsWith('$prefix-'))
        .firstOrNull;
    if (quest == null) return;
    _advanceMission(quest);
  }

  void _progressQuest(int index) => _advanceMission(quests[index]);

  void _advanceMission(LiteQuest quest) {
    if (quest.complete) return;
    quest.current++;
    if (quest.complete) {
      obser += quest.reward;
      for (final fighter in coopFighters) {
        fighter.obser += quest.reward;
      }
      achievements.add(quest.id);
      if (quest.major) crystals++;
    }
  }

  bool interact() {
    if (isGhost() && !hasControlledGhostBody()) return tapGhostPossession();
    if (fightBanditRopes() ||
        shakeRedGrip() ||
        interactPosteaOrganization() ||
        enterBossRush() ||
        challengeBaghest())
      return true;
    if (useRest()) return true;
    if (canOpenShop) {
      if (campPatrols &&
          stage == 0 &&
          !stageClear &&
          achievements.add('borsa-della-palizzata')) {
        _awardPartyObser(12);
        message = 'Borsa della palizzata · +12 Obser.';
      }
      shopOpen = true;
      return true;
    }
    if (hasPortalNearby) {
      message = 'Raggiungi il portale del prossimo piano.';
      return true;
    }
    if (isGhost()) return tapGhostPossession();
    return beginReload();
  }

  bool beginReload() {
    if (!finished && !shopOpen && !rescuing && _beginPistolReload())
      return true;
    if (finished ||
        shopOpen ||
        rescuing ||
        reloading ||
        !hasBow() ||
        _arrows == bowCapacity) {
      return false;
    }
    _reloadRemaining = reloadDuration;
    message = 'Ricarica in corso…';
    return true;
  }

  double downedCoopRemaining([LiteCoopFighter? fighter]) {
    final deadline = _downedCoopDeadlines[fighter?.id ?? 0];
    if (deadline == null || (fighter?.hp ?? hp) > 0) return 0;
    return max(0, deadline - time);
  }

  double revivalTokenRemaining([LiteCoopFighter? fighter]) =>
      (fighter?.supply ?? supply).token ? downedCoopRemaining(fighter) : 0;

  bool _revivalTokenPending([LiteCoopFighter? fighter]) =>
      (fighter?.hp ?? hp) <= 0 &&
      (fighter?.supply ?? supply).token &&
      _downedCoopDeadlines.containsKey(fighter?.id ?? 0);

  bool get _partyHasPendingRevivalToken =>
      _downedCoopDeadlines.isNotEmpty &&
      (_revivalTokenPending() || coopFighters.any(_revivalTokenPending));

  void _queueCoopRescue([LiteCoopFighter? fighter]) {
    final id = fighter?.id ?? 0;
    _ghosts.remove(id);
    _downedCoopDeadlines[id] = time + allyRescueWindow;
  }

  void _leaveHostDown() {
    _queueCoopRescue();
    _windup = 0;
    _burstTime = 0;
    _block.held = false;
    endRescue();
    message = 'Sei a terra. Gli altri giocatori possono continuare.';
  }

  void _tickDownedCoopPlayers() {
    if (_downedCoopDeadlines.isEmpty) return;
    final canContinue =
        canActAsFighter() ||
        _partyHasPendingRevivalToken ||
        coopFighters.any(canActAsFighter);

    void resolve([LiteCoopFighter? fighter]) {
      final id = fighter?.id ?? 0;
      final deadline = _downedCoopDeadlines[id];
      if (deadline == null) return;
      if (!canContinue || (fighter?.hp ?? hp) > 0) {
        _downedCoopDeadlines.remove(id);
      } else if (deadline - time <= 1e-9) {
        _downedCoopDeadlines.remove(id);
        if (!_consumeRevivalToken(fighter)) this._enterGhost(fighter);
      }
    }

    resolve();
    for (final fighter in coopFighters) {
      resolve(fighter);
    }
  }

  void _restoreDownedCoopPlayers(Object? saved) {
    if (playerCount < 2 || saved is! Map) return;

    void restore([LiteCoopFighter? fighter]) {
      if ((fighter?.hp ?? hp) > 0) return;
      final id = fighter?.id ?? 0;
      final remaining = saved[id.toString()];
      if (remaining is num && remaining.isFinite && remaining >= 0) {
        _downedCoopDeadlines[id] = time + min(remaining, allyRescueWindow);
      }
    }

    restore();
    for (final fighter in coopFighters) {
      restore(fighter);
    }
  }

  _LiteRescue? _rescueFor(LiteCoopFighter? fighter) =>
      fighter == null ? _rescue : fighter._rescue;

  bool beginRescue([LiteCoopFighter? fighter]) {
    if (briganteTrapMoving(fighter?.id ?? 0) ||
        finished ||
        shopOpen ||
        (fighter == null ? hostDown : fighter.hp <= 0 || !fighter.connected) ||
        _rescueFor(fighter) != null ||
        (fighter?._windup ?? _windup) > 0)
      return false;
    final target = _nearbyRescueTarget(fighter);
    if (target == null) return false;
    if ((fighter?.hero ?? hero) == LiteHero.diavolo) {
      final ally = target.ally;
      if (ally?.companion?.isFlameDemon == true &&
          ally?.ownerId == (fighter?.id ?? 0)) {
        message = 'è una perdita di tempo è solo un inutile demone';
        return false;
      }
      message = 'tu mi servi ancora';
    }
    final rescue = _LiteRescue(
      target,
      hasBow(fighter) && (fighter?.arrows ?? _arrows) < bowCapacity,
    );
    if (fighter == null) {
      _rescue = rescue;
    } else {
      fighter._rescue = rescue;
    }
    return true;
  }

  void endRescue([LiteCoopFighter? fighter]) {
    if (fighter == null) {
      _rescue = null;
    } else {
      fighter._rescue = null;
    }
  }

  void _tickRescue(double elapsed, [LiteCoopFighter? fighter]) {
    final rescue = _rescueFor(fighter)!;
    final ally = rescue.target.ally;
    final down = switch (ally) {
      null => hostDown && !isGhost(),
      LiteCoopFighter() when !ally.hired =>
        ally.connected && ally.hp <= 0 && !isGhost(ally),
      _ => ally.down,
    };
    final from = fighter?.position ?? position;
    final to = ally?.position ?? position;
    if (!down ||
        _distanceSquared(from, to) > rescueRadius * rescueRadius ||
        _lineBlocked(from, to)) {
      endRescue(fighter);
      return;
    }
    final paused = min(elapsed, rescue.pause);
    rescue.pause -= paused;
    rescue.elapsed += elapsed - paused;
    if (rescue.elapsed + 1e-9 < rescueDuration) return;
    final restoredHp = ((ally?.maxHp ?? maxHp) * rescueHealthFraction)
        .ceilToDouble();
    if (ally == null) {
      _clearCoopDownState(0);
      hp = restoredHp;
      _hitProtectionRemaining = shieldHitProtection;
      _rescuedAt = time;
    } else {
      ally
        ..hp = restoredHp
        ..downRemaining = 0;
      if (ally is LiteCoopFighter) {
        _clearCoopDownState(ally.id);
        ally._protection = shieldHitProtection;
        ally._rescuedAt = time;
      }
    }
    if (rescue.reload) {
      if (fighter == null) {
        _arrows = bowCapacity;
        _reloadRemaining = 0;
      } else {
        fighter
          ..arrows = bowCapacity
          .._reload = 0;
      }
    }
    message = rescue.reload
        ? 'Alleato rialzato e arco ricaricato.'
        : 'Alleato rialzato.';
    endRescue(fighter);
  }

  void closeShop() => shopOpen = false;

  bool buyPotion() {
    if (!shopOpen || obser < potionPrice || hp >= maxHp) return false;
    obser -= potionPrice;
    _healFighter(maxHp * .25);
    message = 'Foglia di Linfa Viva acquistata. Hai recuperato Vita.';
    return true;
  }

  bool buyDodgeUpgrade() {
    if (!shopOpen ||
        hero != LiteHero.evasore ||
        obser < dodgeUpgradePrice ||
        dodgeLevel >= 3) {
      return false;
    }
    obser -= dodgeUpgradePrice;
    dodgeLevel++;
    maxDodgeCharges++;
    dodgeCharges = maxDodgeCharges;
    message = 'Schivata potenziata. Cariche: $maxDodgeCharges.';
    return true;
  }

  bool buyWeapon(LiteWeapon item) {
    if (!canBuyWeapon(item)) return false;
    if (!_reserveInventoryWeapon(item, null)) return false;
    obser -= priceForWeapon(item);
    ownedWeapons.add(item);
    message = '${item.label} aggiunto all’equipaggiamento.';
    return true;
  }

  bool switchWeapon([int direction = 1]) => switchCombatWeapon(direction);

  bool advance([LiteBiome? destination]) {
    if (!hasPortalNearby || shopOpen) return false;
    if (inBanditEscape) return _advanceBanditEscape(destination);
    if (inDesertEye) return _leaveDesertEye();
    if (solarBossWaiting) return enterSolarBoss();
    if (canChooseActTwo) return false;
    if (nextActTwoRoom) return advanceActTwo();
    if (inSecretAct) return advanceSecretAct();
    if (inThirdAct) return advanceThirdAct();
    return _nextFloor(destination);
  }

  bool advanceCoop(LiteBiome destination) =>
      playerCount > 1 &&
      coopPortalOpen &&
      !canChooseActTwo &&
      (inBanditEscape
          ? _advanceBanditEscape(destination)
          : inDesertEye
          ? _leaveDesertEye()
          : solarBossWaiting
          ? enterSolarBoss()
          : nextActTwoRoom
          ? advanceActTwo()
          : inSecretAct
          ? advanceSecretAct(remote: true)
          : inThirdAct
          ? advanceThirdAct(remote: true)
          : _nextFloor(destination));

  bool _nextFloor(LiteBiome? destination) {
    _noteFaunaCleared();
    final unlocked =
        eliteDefeated &&
        _specialKind(stage) == LiteEnemyKind.forestDemon &&
        clones.any(
          (ally) =>
              ally.companion == LiteCompanion.vedetta &&
              ally.hp > 0 &&
              ally.expiresAfter == null,
        ) &&
        achievements.add(unlockScostubandito);
    for (final ally in clones) {
      final character = ally.companion?.questHero;
      if (character != null &&
          character != LiteHero.scostubandito &&
          ally.hp > 0 &&
          ally.expiresAfter == null &&
          stage > (ally.recruitedFloor ?? -1)) {
        achievements.add(heroUnlockKey(character));
      }
    }
    final next = destination ?? routeBiomes.first;
    _inventoryDrops.clear();
    stage++;
    biome = next;
    _startStage();
    if (unlocked) message = 'Scostubandito sbloccato per le nuove run.';
    return true;
  }

  Map<String, dynamic> toJson({
    bool includeEffects = false,
    bool shortProjectileOrigins = false,
  }) => {
    if (_sightArena == inputArena) 'humanSight': _sightFrame,
    if (_solrelMarks.isNotEmpty) 'solrelMarks': _saveSolrelMarks(),
    if (_assassinStealth.hasState) 'assassinStealth': _assassinStealth.frame,
    if (_alertSignals.arena == inputArena)
      'alertSignals': _alertSignals.frame(includeEffects),
    if (_bossRush?.arena == inputArena) 'bossRush': _bossRush!.frame,
    if (_activePosteaOrganization case final organization?)
      'posteaOrganization': organization.frame,
    if (_recentBossDefeats.isNotEmpty)
      'bossDefeats': [for (final boss in _recentBossDefeats) boss.frame],
    if (_eyeSymbols > 0) 'eyeSymbols': _eyeSymbols,
    if (_eyeSymbolBosses.isNotEmpty)
      'eyeSymbolBosses': _eyeSymbolBosses.toList(),
    if (_eyeRelicUpgrades.isNotEmpty) 'eyeRelicUpgrades': _eyeRelicUpgradeFrame,
    if (_banditEscape case final camp?) 'banditEscape': camp.frame,
    if (_fayrekFlights.isNotEmpty)
      'fayrekFlights': [
        for (final entry in _fayrekFlights.entries)
          [
            entry.key,
            _savePoint(entry.value.heading),
            entry.value.distance,
            entry.value.source,
          ],
      ],
    if (_banditHunt.floor == stage && _banditHunt.kills.isNotEmpty)
      'banditHunt': _banditHunt.frame,
    if (progressId != null) 'progressId': progressId,
    if (hero == LiteHero.assassino) 'assassinTactical': assassinTactical,
    'customAttributes': customAttributes,
    'attributeGrowth': _attributes.frame,
    if (hero == LiteHero.assassino && _assassinQuiet > 0)
      'assassinQuiet': _assassinQuiet,
    if (assassinBoxActive) 'assassinBox': _assassinBox.witnesses.toList(),
    if (actRelics.isNotEmpty)
      'actRelics': actRelics.map((relic) => relic.name).toList(),
    if (_actRelicClaims > 0) 'actRelicClaims': _actRelicClaims,
    if (_actRelicRevision > 0) 'actRelicRevision': _actRelicRevision,
    if (weaponArtCooldown > 0) 'weaponArtCooldown': weaponArtCooldown,
    if (restHub) 'restHub': true,
    if (realm case final area?) ...{'realm': area.name, 'actRoom': actRoom},
    if (inThirdAct) ...{'thirdRoom': thirdRoom, 'thirdRoute': 2},
    if (_roomCloudWeather case final weather?) 'cloudWeather': weather.frame,
    if (_thirdSideRoute case final route?) ...{
      route.marker: true,
      if (_thirdSideGuard != null) route.guardKey: _thirdSideGuard,
    },
    if (thirdMarket != null) 'thirdMarket': true,
    if (inSecretAct) 'secret': _secretFrame(),
    if (baghestFight) ...{
      'baghestArena': _baghestEncounter,
      if (_redGrips.isNotEmpty)
        'grips': _redGrips.map(
          (id, remaining) => MapEntry(id.toString(), remaining),
        ),
    },
    if (_dashLandings.isNotEmpty) 'padDashes': _padFrames,
    if (_openedFloorChests.isNotEmpty)
      'openedFloorChests': Map.of(_openedFloorChests),
    if (_takenLooseProps.isNotEmpty)
      'takenLooseProps': Map.of(_takenLooseProps),
    if (_heldLooseProps.isNotEmpty) 'heldLooseProps': _heldLoosePropFrames,
    if (_floorTrapArena != null &&
        (_floorTrapEruptions.isNotEmpty || _floorTrapEnemyHits.isNotEmpty)) ...{
      'floorTrapArena': _floorTrapArena,
      'floorContactTraps': _floorTrapFrames,
    },
    ..._floorExplorationFrame,
    if (_briganteTrapRescues.isNotEmpty)
      'briganteTrapRescues': [
        for (final rescue in briganteTrapRescues) rescue._frame,
      ],
    if (_ghosts.isNotEmpty) 'ghosts': _ghostFrames,
    if (_ghostVictories.isNotEmpty) 'ghostVictories': _ghostVictories.toList(),
    if (_ghostProfileVictories.isNotEmpty)
      'ghostProfileVictories': [
        for (final entry in _ghostProfileVictories.entries)
          [entry.key, entry.value.toList()],
      ],
    if (_ghostPossessions.isNotEmpty) 'ghostPossessions': _ghostPossessionFrames,
    if (_companionCombatCues.values.any((cue) => cue.until >= time))
      'companionCues': [
        for (final entry in _companionCombatCues.entries)
          if (entry.value.until >= time)
            [entry.key, entry.value.enemy, entry.value.until],
      ],
    if (_revivalEye.spentRooms.isNotEmpty)
      'revivalEyeUsed': _revivalEye.spentRooms.toList(),
    if (hasFloorMap) ...{
      'mappedFloor': _mappedFloor,
      'mappedSectors': _mappedSectors,
      if (_mapWaypoint case final pin?) 'mapPoint': _savePoint(pin),
    },
    if (hasFloorWings) 'floorWings': _floorWingsFrame,
    if (_secretRelics.isNotEmpty) 'secretRelics': _secretRelicFrame,
    if (_clownHammerSwings.isNotEmpty) 'clownHammer': _clownHammerFrame,
    if (pocketWatchActive) 'pocketWatch': _pocketWatch.frame,
    if (_briganteDaggers.isNotEmpty)
      'briganteDaggers': {
        for (final entry in _briganteDaggers.entries)
          entry.key.toString(): entry.value._frame,
      },
    if (_daggerDeceivedEnemies.isNotEmpty)
      'daggerDeceivedEnemies': _daggerDeceivedEnemies.toList(),
    if (_arenaEventStart != null) 'arenaEventStart': _arenaEventStart,
    if (_expansionArenas.isNotEmpty)
      'expansionArenas': _expansionArenas.values
          .map((state) => state.frame)
          .toList(),
    if (_annexArena case final state?
        when state.room == inputArena &&
            state.phase != LiteAnnexArenaPhase.hidden)
      'annexArena': state.frame,
    if (_claimedWell != null) 'claimedWell': _claimedWell,
    if (solarPhase case final phase?) 'solarPhase': phase.name,
    if (solarStairs case final stairs?) 'solarStairs': _savePoint(stairs),
    if (fauna.isNotEmpty)
      'fauna': fauna
          .map((animal) => animal._json(includeEffects: includeEffects))
          .toList(),
    if (_provokedRooms.isNotEmpty) 'provokedRooms': _provokedRooms.toList(),
    if (_nature.hasState) 'motherNature': _nature.toJson(inputArena),
    if (_sparedRooms.isNotEmpty) 'sparedRooms': _sparedRooms.toList(),
    if (supply.active) 'supplies': supply.frame,
    if (_partyRevivalTokenPurchases > 0)
      'partyRevivalTokenPurchases': _partyRevivalTokenPurchases,
    if (_goblinWave > 0) 'goblinWave': _goblinWave,
    if (_desertEye case final eye?) 'desertEye': eye.frame,
    if (allowGlue) 'allowGlue': true,
    if (allowMechanicalChicken) 'allowMechanicalChicken': true,
    if (groundShots.isNotEmpty)
      'groundShots': groundShots.map((floor) => floor.frame).toList(),
    if (_stareyesWaves.isNotEmpty)
      'stareyesWaves': _stareyesWaves.map((wave) => wave._frame).toList(),
    if (slimeKills > 0) 'slimeKills': slimeKills,
    'version':
        !includeEffects && _inventoryDrops.any((drop) => drop.fusion != null)
        ? _fusedDropSaveVersion
        : schemaVersion,
    'campaignVersion': _campaignVersion,
    if (_tctMatch case final match?) ...{
      'tctMatch': match.toJson(),
      'tctRound': _tctRound,
      if (_tctFoodGuardSpent.isNotEmpty)
        'tctFoodGuardSpent': _tctFoodGuardSpent.toList(),
      if (_tctPotionsUsed.isNotEmpty) 'tctPotionsUsed': Map.of(_tctPotionsUsed),
      if (_tctShock.isNotEmpty || _tctPetStun.isNotEmpty)
        'tctCompanionConditions': [
          for (final id in {..._tctShock.keys, ..._tctPetStun.keys})
            [id, _tctShock[id] ?? 0, _tctPetStun[id] ?? 0],
        ],
      if (_tctCompanions.isNotEmpty)
        'tctCompanions': [
          for (final entry in _tctCompanions.entries)
            [entry.key, entry.value.slot, entry.value.order],
        ],
    },
    if (lastStage == _legacyFinalStage) 'legacyFinal': true,
    if (_legacyVeyrthFinal) 'legacyVeyrthFinal': true,
    if (_legacyOrdinary23 && stage == veyrthStage) 'legacyOrdinary23': true,
    'seed': seed,
    if (_seed67Challenge) 'seed67Challenge': true,
    // Keep an old seed 67 checkpoint on its original floor coordinates.
    if (_seed67Map && stage == 0) ...{
      'seed67Map': 1,
      if (!explorationRoutes && _reachedChamber) 'reachedChamber': true,
    },
    if (explorationRoutes) ...{
      'explorationRoutes': true,
      'suspendedRoutes': suspendedRoutes,
      if (compassChambers) 'compassChambers': true,
      if (_compassChamberIndex case final index?) 'compassChamber': index,
      if (_suspendedFloor) 'suspendedFloor': true,
      if (_routedFloorArena case final arena?) 'routedFloorArena': arena,
      if (_regionalRoutes) 'regionalRoutes': true,
      // Positions and obstacles on checkpoints without this marker use the older floor geometry.
      if (_remoteBossChamber) 'remoteBossChamber': true,
      if (_reachedChamber) 'reachedChamber': true,
    },
    if (upgrades.isNotEmpty) 'upgrades': LitePermanentUpgrade.encode(upgrades),
    'playerCount': playerCount,
    if (canonicalEncounters) 'canonPools': 1,
    if (cyclicFloorEncounters) 'floorCycle': 1,
    if (bossShieldRules) 'bossShieldRules': 1,
    if (coopOpeningLifeBalance) 'coopOpeningLife': 1,
    if (coopOpeningQuantityBalance) 'coopOpeningQuantity': 1,
    if (coopOpeningDamageBalance) 'coopOpeningDamage': 1,
    if (rareRevivalSites) 'rareRevivalSites': true,
    'rng': _rng.state,
    'hero': hero.name,
    'difficulty': difficulty.name,
    'biome': biome.name,
    'floorLayout': floorLayout.name,
    if (arenaTrial case final trial?) ...{
      'arenaTrial': trial.name,
      'trialStart': _trialStart,
    },
    'startingBiome': _startingBiome.name,
    'weapon': weapon.name,
    'stage': stage,
    'level': level,
    'exp': exp,
    'obser': obser,
    'crystals': crystals,
    'bossCrystalGrades': [...bossCrystalGrades],
    'ascensionDust': ascensionDust,
    if (_tctMatch == null) 'dustZones': _dustZones.toList(),
    if (_legacyHostDustZones.isNotEmpty)
      'legacyHostDustZones': _legacyHostDustZones.toList(),
    'spentOculum': spentOculum,
    'livesRemaining': livesRemaining,
    'hp': hp,
    if (includeEffects && _rescue != null) 'rescue': _rescue!.frame,
    if (plagueForm) 'plagueForm': _plagueFormRemaining,
    if (_mimic case final form?) 'mimic': form.frame,
    if (_night.active) 'night': _night.frame,
    if (conditions._frame case final active?) 'conditions': active,
    'oculum': oculum,
    'shield': shield,
    'powers': _savePowers(_powerRanks),
    if (_enemyMemory._records.isNotEmpty) 'enemyMemory': _enemyMemory.frame,
    if (_enemyMemoryCheckpoint case final checkpoint?)
      'enemyMemoryCheckpoint': checkpoint.toJson(),
    if (_lastImpostorCheck >= 0) 'impostorCheck': _lastImpostorCheck,
    if (_impostorFloors.isNotEmpty) 'impostorFloors': [..._impostorFloors],
    if (_marketRanks.isNotEmpty)
      'marketRanks': _marketRanks.map(
        (item, rank) => MapEntry(item.name, rank),
      ),
    'powerOffers': _powerOffers.map((power) => power.name).toList(),
    'position': _savePoint(position),
    'aim': _savePoint(aim),
    'enemies': enemies
        .map((enemy) => enemy._json(includeEffects: includeEffects))
        .toList(),
    if (includeEffects) ...{
      'stride': stride._frame(),
      (hero == LiteHero.evasore && weapon == LiteWeapon.arco
          ? 'strideFacing'
          : LiteStride._wireFacingKey): ?stride._frameFacing,
    },
    if (_briganteGuardWaves.isNotEmpty)
      'briganteGuardWaves': _briganteGuardWaves
          .map((wave) => wave._frame())
          .toList(),
    if (_iceChill.isNotEmpty)
      'iceChill': {
        for (final entry in _iceChill.entries)
          entry.key.toString(): entry.value,
      },
    if (includeEffects && _idleFor.isNotEmpty)
      'idleScenes': {
        for (final entry in _idleFor.entries)
          if (entry.value >= idleSceneDelay ||
              stillnessRingInvisible(entry.key))
            entry.key.toString(): entry.value,
      },
    if (includeEffects && _openScenes.isNotEmpty)
      'openScenes': _openScenes.map((scene) => scene._frame()).toList(),
    if (_shadowRays.isNotEmpty)
      'shadowRays': _shadowRays.values.map((ray) => ray._frame()).toList(),
    if (includeEffects && stride.speed > .1 && stride.walking != null)
      'strideWalking': stride.walking,
    if (includeEffects && _burstTraces.isNotEmpty)
      'burstTraces': _burstTraces.entries
          .map((entry) => entry.value._frame(entry.key))
          .toList(),
    if (includeEffects && _combatImpacts.isNotEmpty)
      'impacts': _combatImpacts
          .skip(max(0, _combatImpacts.length - 16))
          .map((impact) => impact._frame())
          .toList(),
    'projectiles': [
      for (final projectile in projectiles)
        projectile._json(
          compactWire: includeEffects,
          shortOrigin: includeEffects && shortProjectileOrigins,
        ),
    ],
    if (_divoramituFields.isNotEmpty)
      'divoramituFields': _divoramituFields
          .map((field) => field._frame)
          .toList(),
    'clones': clones
        .map(
          (clone) => clone is LiteCoopFighter && clone.hired
              ? clone._wire(time: time, includeEffects: includeEffects)
              : clone._json(includeEffects: includeEffects),
        )
        .toList(),
    if (_hiredAt.isNotEmpty)
      'hiredAt': _hiredAt.map((receipt) => [receipt.$1, receipt.$2]).toList(),
    if (coopFighters.isNotEmpty)
      'fighters': coopFighters
          .map(
            (fighter) =>
                fighter._wire(time: time, includeEffects: includeEffects),
          )
          .toList(),
    'obstacles': obstacles.map((wall) => wall._json()).toList(),
    'loot': loot.map((item) => item._json()).toList(),
    'quests': quests.map((quest) => quest._json()).toList(),
    if (_optionalMissions.isNotEmpty)
      'optionalMissions': _optionalMissions
          .map((mission) => mission._json())
          .toList(),
    'ownedWeapons': ownedWeapons.map((item) => item.name).toList(),
    ..._quickLoadout.frame,
    'scrolls': [...scrolls],
    'equippedScrolls': equippedScrolls.map((item) => item.name).toList(),
    'learnedScrolls': learnedScrolls.map((item) => item.name).toList(),
    'achievements': achievements.toList(),
    'dodgeCharges': dodgeCharges,
    'maxDodgeCharges': maxDodgeCharges,
    'dodgeLevel': dodgeLevel,
    'time': time,
    if (_downedCoopDeadlines.isNotEmpty)
      'downedCoop': {
        for (final entry in _downedCoopDeadlines.entries)
          entry.key.toString(): max(0, entry.value - time),
      },
    'stageClear': stageClear,
    if (_irideHealingFrame() case final data?) 'irideHealing': data,
    if (bossFloorSkullStartedAt case final start?
        when includeEffects &&
            time - start < LiteBossFloorSkull.breakupDuration)
      'bossFloorSkull': [inputArena, start],
    'eliteDefeated': eliteDefeated,
    'dead': dead,
    'victorious': victorious,
    'finalBossDefeated': _finalBossDefeated,
    if (_activeBeam != null) 'activeBeam': _activeBeam!._json(obstacles),
    'shopOpen': shopOpen,
    'restUsed': restUsed,
    'eliteReleased': _eliteReleased,
    'nextId': _nextId,
    if (_inventoryDrops.isNotEmpty)
      'inventoryDrops': [for (final drop in _inventoryDrops) drop._frame],
    if (_allyTradeRevision > 0) 'allyTradeRevision': _allyTradeRevision,
    if (_rarePetSold) 'rarePetSold': true,
    if (includeEffects && _allyTrades.isNotEmpty)
      'allyTrades': _allyTrades.map((trade) => trade._frame).toList(),
    'attackCooldown': _attackCooldown,
    'windup': _windup,
    if (includeEffects && weaponReleaseAge(time) != null)
      'weaponReleasedAt': _weaponReleasedAt,
    if (includeEffects && secondBladeReleaseAge(time) != null)
      'secondBladeReleasedAt': _secondBladeReleasedAt,
    if (includeEffects && rescuedAge(time) != null) 'rescuedAt': _rescuedAt,
    'invulnerability': _invulnerability,
    'hitProtectionRemaining': _hitProtectionRemaining,
    if (_clashRemaining > 0) 'clashRemaining': _clashRemaining,
    'burstTime': _burstTime,
    'burstSpeed': _burstSpeed,
    'dashCooldown': _dashCooldown,
    if (_block.worn) 'blockWear': _block.frame,
    if (_block.exposed) 'blockExposedFor': _block.exposedFor,
    if (_block.effectsFrame case final effects?) 'blockEffects': effects,
    if (includeEffects && blocking) 'blocking': true,
    if (_openCombatRooms.isNotEmpty)
      'openCombatRooms': _openCombatRooms.toList(),
    if (_openCooldown > 0) 'openCooldown': _openCooldown,
    if (_openUsedInRoom > 0) 'openUsedInRoom': _openUsedInRoom,
    if (hero == LiteHero.scostubandito) 'banditSkills': _bandit.frame,
    'dodgeRecharge': _dodgeRecharge,
    if (_springCooldown > 0) 'springCooldown': _springCooldown,
    if (_staffCooldown > 0) 'staffCooldown': _staffCooldown,
    if (_chakramRecovery > 0) 'chakramRecovery': _chakramRecovery,
    if (_bombCooldown > 0) 'bombCooldown': _bombCooldown,
    if (hero == LiteHero.ashley) 'springPose': _springPose,
    'scrollCooldown': _scrollCooldown,
    'arrows': _arrows,
    'reloadRemaining': _reloadRemaining,
    'burstDirection': _savePoint(_burstDirection),
    'strikeDirection': _savePoint(_strikeDirection),
    'lastMove': _savePoint(_lastMove),
    'message': message,
  };

  factory LiteRun.fromJson(
    Map<String, dynamic> json, {
    bool enableCompassChambers = false,
    bool fromCoopFrame = false,
  }) {
    if (json['version'] != schemaVersion &&
        json['version'] != _fusedDropSaveVersion) {
      throw const FormatException(
        'Versione del salvataggio Oculum RL non riconosciuta.',
      );
    }
    final run = LiteRun(
      seed: _int(json['seed']),
      // Existing attempts keep their balance until a new run is started.
      enableSeed67Challenge: json['seed67Challenge'] == true,
      customAttributes: json['customAttributes'] == true,
      assassinTactical: json['assassinTactical'] == true,
      progressId: json['progressId'] as String?,
      allowGlue: json['allowGlue'] == true,
      allowMechanicalChicken: json['allowMechanicalChicken'] == true,
      explorationRoutes: json['explorationRoutes'] == true,
      // Keep old coordinates for the floor in this frame. Enable the
      // new layout when a resumed campaign generates its next floor.
      compassChambers: enableCompassChambers || json['compassChambers'] == true,
      canonicalEncounters: json['canonPools'] == 1,
      cyclicFloorEncounters: json['floorCycle'] == 1,
      // Preserve the encounter balance of campaigns started before this rule.
      bossShieldRules: json['bossShieldRules'] == 1,
      coopOpeningLifeBalance: json['coopOpeningLife'] == 1,
      coopOpeningQuantityBalance: json['coopOpeningQuantity'] == 1,
      coopOpeningDamageBalance: json['coopOpeningDamage'] == 1,
      rareRevivalSites: json['rareRevivalSites'] == true,
      enableSeed67Map: json['seed67Map'] == 1,
      suspendedRoutes:
          json['explorationRoutes'] == true && json['suspendedRoutes'] != false,
      upgrades: LitePermanentUpgrade.read(json['upgrades']),
      hero: _enum(LiteHero.values, json['hero'], LiteHero.evasore),
      weapon: _enum(LiteWeapon.values, json['weapon'], LiteWeapon.spadaScudo),
      difficulty: _enum(
        LiteDifficulty.values,
        json['difficulty'],
        LiteDifficulty.medio,
      ),
      biome: _enum(LiteBiome.values, json['biome'], LiteBiome.campo),
      playerCount: _int(json['playerCount'], 1),
    );
    run._suspendedFloor = json['suspendedFloor'] == true && run.suspendedRoutes;
    run._routedFloorArena =
        run._suspendedFloor && json['routedFloorArena'] is String
        ? json['routedFloorArena'] as String
        : null;
    run._regionalRoutes = json['regionalRoutes'] == true;
    run._remoteBossChamber = json['remoteBossChamber'] == true;
    run._reachedChamber = json['reachedChamber'] == true;
    final compassIndex = json['compassChamber'];
    run._compassChamberIndex =
        run.compassChambers &&
            compassIndex is int &&
            compassIndex >= 0 &&
            compassIndex < 8
        ? compassIndex
        : null;
    run.weapon = _assassinPrimary(
      run.hero,
      _enum(LiteWeapon.values, json['weapon'], run.weapon),
      tactical: run.assassinTactical,
    );
    run._rng.restore(json['rng']);
    run._arrows = _int(json['arrows'], bowCapacity).clamp(0, bowCapacity);
    run._reloadRemaining = _num(json['reloadRemaining'])
        .clamp(0.0, reloadDuration);
    final savedCampaign = _int(json['campaignVersion']);
    final legacyCampaign = savedCampaign < 1;
    final savedStage = _int(json['stage'], legacyCampaign ? 1 : 0);
    if (savedStage == _legacyFinalStage &&
        (savedCampaign < 2 || json['legacyFinal'] == true)) {
      run._lastStage = _legacyFinalStage;
    }
    run._legacyVeyrthFinal =
        run.lastStage == _legacyFinalStage ||
        savedStage == finalStage && savedCampaign < 3 ||
        json['legacyVeyrthFinal'] == true;
    run._legacyOrdinary23 =
        savedStage == veyrthStage &&
        (savedCampaign == 2 || json['legacyOrdinary23'] == true);
    run.stage = savedStage.clamp(0, run.lastStage);
    run._startingBiome = _enum(
      LiteBiome.values,
      json['startingBiome'],
      run.biome,
    );
    run.floorLayout = _enum(
      LiteFloorLayout.values,
      json['floorLayout'],
      LiteFloorLayout.standard,
    );
    run._powerRanks.addAll(_readPowers(json['powers']));
    run._enemyMemory.restore(json['enemyMemory']);
    final memoryCheckpoint = LiteEnemyMemoryCheckpoint.read(
      json['enemyMemoryCheckpoint'],
    );
    if (memoryCheckpoint != null && run._ownsEnemyMemory(memoryCheckpoint)) {
      run._enemyMemoryCheckpoint = memoryCheckpoint;
    }
    run
      .._lastImpostorCheck = _int(json['impostorCheck'], -1)
      .._impostorFloors.addAll(
        _list(json['impostorFloors'])
            .whereType<int>()
            .where((floor) => floor >= 13 && floor <= 120)
            .toSet()
            .take(3),
      );
    run._restorePaidMarketRanks(json['marketRanks']);
    final savedOffers = _list(json['powerOffers']);
    run._powerOffers.addAll(
      savedOffers
          .map(
            (name) => LitePowerUp.values
                .where((item) => item.name == name)
                .firstOrNull,
          )
          .whereType<LitePowerUp>()
          .where((power) => run.powerRank(power) < LitePowerUp.maxRank)
          .toSet()
          .take(3),
    );
    run.level = max(1, _int(json['level'], 1));
    run._attributes.restore(json['attributeGrowth'], run.level);
    run.exp = _int(json['exp']);
    run.obser = _int(json['obser']);
    run.crystals = _int(json['crystals']);
    run.bossCrystalGrades.addAll(
      _list(json['bossCrystalGrades']).whereType<int>(),
    );
    run.ascensionDust = max(0, _int(json['ascensionDust']));
    run.spentOculum = _int(json['spentOculum']);
    run.livesRemaining = _int(json['livesRemaining']);
    run._plagueFormRemaining = _num(json['plagueForm'])
        .clamp(0.0, plagueDurationFor(3));
    run.slimeKills = _int(json['slimeKills']).clamp(0, 10);
    run._goblinWave = _int(json['goblinWave']).clamp(0, 8);
    if (run.biome == LiteBiome.deserto && run.explorationRoutes) {
      run._desertEye = _LiteDesertEye.read(json['desertEye']);
    }
    run.groundShots
      ..clear()
      ..addAll(
        _list(json['groundShots'])
            .take(28)
            .map(LiteGroundShot.read)
            .whereType<LiteGroundShot>(),
      );
    run._night.restore(json['night']);
    run.conditions._restore(json['conditions'], _num(json['hp']));
    for (final name in _list(json['actRelics']).take(3)) {
      final relic = LiteActRelic.values
          .where((item) => item.name == name)
          .firstOrNull;
      if (relic != null) run.actRelics.add(relic);
    }
    run._actRelicClaims = _int(json['actRelicClaims']).clamp(0, 3);
    run._actRelicRevision = max(0, _int(json['actRelicRevision']));
    run.restHub = json['restHub'] == true;
    run.weaponArtCooldown = _num(json['weaponArtCooldown'])
        .clamp(0, LiteWeaponArt.weaponArtRecovery);
    run.realm = LiteRealm.values
        .where((area) => area.name == json['realm'])
        .firstOrNull;
    run.actRoom = run.realm == null
        ? 0
        : _int(json['actRoom'], 1).clamp(1, LiteSecondAct.actTwoRooms);
    run.solarPhase = LiteSolarPhase.values
        .where((phase) => phase.name == json['solarPhase'])
        .firstOrNull;
    if (json['solarStairs'] is List)
      run.solarStairs = _point(json['solarStairs']);
    run.supply.restore(json['supplies']);
    run._partyRevivalTokenPurchases = max(
      0,
      _int(json['partyRevivalTokenPurchases']),
    );
    if (run.hero == LiteHero.doppelganger)
      run._mimic = LiteMimicForm.read(json['mimic']);
    run.hp = _num(json['hp'], run.maxHp);
    run._assassinQuiet = _num(json['assassinQuiet'])
        .clamp(0, _assassinQuietDelay);
    run._assassinBox.restore(json['assassinBox']);
    run._rescueSnapshot = _readRescueStatus(json['rescue']);
    run.oculum = _num(json['oculum'], run.maxOculum);
    run.shield = _num(json['shield']);
    run.position = _point(json['position']);
    run.aim = _point(json['aim']);
    void load<T>(
      List<T> output,
      Object? input,
      T Function(Map<String, dynamic>) decode,
    ) {
      output
        ..clear()
        ..addAll(
          _list(input)
              .whereType<Map>()
              .map((item) => decode(Map<String, dynamic>.from(item))),
        );
    }

    load(run.enemies, json['enemies'], LiteEnemy._read);
    load(run.clones, json['clones'], LiteClone._read);
    for (final data in _list(json['hiredAt']).take(512)) {
      if (data case [final int buyer, final String arena]
          when buyer >= 0 && arena.length <= 100) {
        run._hiredAt.add((buyer, arena));
      }
    }
    load(
      run._divoramituFields,
      _list(json['divoramituFields']).take(12).toList(),
      LiteDivoramituField._read,
    );
    load(
      run.coopFighters,
      _list(json['fighters']).take(maxCoopPlayers - 1).toList(),
      (data) => LiteCoopFighter._fromWire(
        data,
        run._power(LitePowerUp.ferroVivo).round(),
      ),
    );
    for (final raw in _list(json['companionCues'])) {
      if (raw case [final int owner, final int enemy, final num until]
          when owner >= 0 && enemy >= 0 && until.isFinite) {
        run._companionCombatCues[owner] = (enemy: enemy, until: until.toDouble());
      }
    }
    load(run.fauna, json['fauna'], LiteEnemy._read);
    run.fauna.removeWhere(
      (animal) =>
          animal.kind != LiteEnemyKind.lupoLunare &&
          animal.kind != LiteEnemyKind.orbryx &&
          animal.kind != LiteEnemyKind.gambio &&
          !animal.kind.fordBoar &&
          !animal.kind.armoredArmadillo &&
          LiteAnimal.forCreature(animal.kind) == null,
    );
    run._sparedRooms.addAll(
      _list(json['sparedRooms'])
          .whereType<int>()
          .where((floor) => floor >= 0 && floor <= run.stage),
    );
    load(run.obstacles, json['obstacles'], LiteObstacle._read);
    load(run.loot, json['loot'], LiteLoot._read);
    load(run.quests, json['quests'], LiteQuest._read);
    load(run._optionalMissions, json['optionalMissions'], LiteQuest._read);
    if (run.quests.length != 3) {
      throw const FormatException('Missioni del piano mancanti.');
    }
    run.ownedWeapons
      ..clear()
      ..addAll(
        _list(json['ownedWeapons'])
            .map((item) => _enum(LiteWeapon.values, item, run.weapon))
            .toSet(),
      );
    if (!run.ownedWeapons.contains(run.weapon)) {
      run.ownedWeapons.add(run.weapon);
    }
    if (run.hero == LiteHero.scostubandito &&
        !run.ownedWeapons.contains(LiteWeapon.fucileScostubandito)) {
      run.ownedWeapons.add(LiteWeapon.fucileScostubandito);
    }
    final quantities = _list(json['scrolls']);
    final equipped = _list(json['equippedScrolls']);
    for (var i = 0; i < run.scrolls.length; i++) {
      if (i < quantities.length) run.scrolls[i] = max(0, _int(quantities[i]));
    }
    for (var i = 0; i < min(equipped.length, run.equippedScrolls.length); i++) {
      run.equippedScrolls[i] = _enum(
        LiteScroll.values,
        equipped[i],
        LiteScroll.ordinary[i],
      );
    }
    run._quickLoadout.restore(json);
    run.learnedScrolls.addAll(
      _list(json['learnedScrolls'])
          .map((item) => _enum(LiteScroll.values, item, LiteScroll.dardo)),
    );
    run.achievements.addAll(_list(json['achievements']).whereType<String>());
    run.dodgeCharges = _int(json['dodgeCharges'], 1);
    run.maxDodgeCharges = _int(json['maxDodgeCharges'], 1);
    run.dodgeLevel = _int(json['dodgeLevel']);
    run.time = _num(json['time']);
    run._restoreSolrelMarks(json['solrelMarks']);
    run._restoreDownedCoopPlayers(json['downedCoop']);
    if (json['arenaEventStart'] is num) {
      run._arenaEventStart = _num(json['arenaEventStart']).clamp(0, run.time);
    } else {
      run._arenaEventStart = null;
    }
    run.arenaTrial = LiteArenaTrial.values
        .where((trial) => trial.name == json['arenaTrial'])
        .firstOrNull;
    run._trialStart = _num(json['trialStart'], run.time).clamp(0.0, run.time);
    run.stride._restore(
      json['stride'],
      walking: json['strideWalking'],
      facing: json['strideFacing'] ?? json[LiteStride._wireFacingKey],
    );
    for (final row in _list(json['shadowRays']).take(maxCoopPlayers * 2)) {
      if (LiteShadowRay._read(row) case final ray?) {
        run._shadowRays[(ray.hostile, ray.casterId)] = ray;
      }
    }
    for (final scene in _list(json['openScenes']).take(maxCoopPlayers + 1)) {
      if (LiteOpenScene._read(scene) case final cinematic?) {
        run._openScenes.add(cinematic);
      }
    }
    run._restoreSecretRelics(json['secretRelics']);
    run._restoreEyeRelicUpgrades(json['eyeRelicUpgrades']);
    run._pocketWatch.restore(json['pocketWatch']);
    if (json['briganteDaggers'] case final Map items) {
      for (final id in [0, ...run.coopFighters.map((fighter) => fighter.id)]) {
        if (LiteBriganteDagger._read(items[id.toString()]) case final blade?) {
          run._briganteDaggers[id] = blade;
        }
      }
    }
    run._daggerDeceivedEnemies.addAll(
      _list(json['daggerDeceivedEnemies']).whereType<int>(),
    );
    if (json['idleScenes'] case final Map ages) {
      for (final id in [0, ...run.coopFighters.map((fighter) => fighter.id)]) {
        final age = _num(ages[id.toString()]);
        final owner = run._coopFighterById(id);
        final threshold =
            run.hasSecretRelic(LiteSecretRelic.stillnessRing, owner)
            ? run.stillnessRingDelay(owner)
            : idleSceneDelay;
        if (age.isFinite && age >= threshold) {
          final hero = owner?.hero ?? run.hero;
          run._idleFor[id] = hero == LiteHero.brigantePet ? age : min(age, 60);
        }
      }
    }
    run._restoreBurstTraces(json['burstTraces']);
    run._briganteGuardWaves
      ..clear()
      ..addAll(
        _list(json['briganteGuardWaves'])
            .take(6)
            .map(LiteBriganteGuardWave._read)
            .nonNulls,
      );
    for (final value in _list(json['impacts']).take(16)) {
      if (LiteCombatImpact._fromFrame(value, run.time) case final impact?) {
        run._combatImpacts.add(impact);
      }
    }
    final savedThird = _int(json['thirdRoom']);
    // The old eleventh room was the prelude. Its residents, loot and
    // checkpoint remain intact before the player opens the new final gate.
    final oldPrelude = json['thirdRoute'] != 2 && savedThird == 11;
    run.thirdRoom = (oldPrelude ? 10 : savedThird).clamp(
      0,
      LiteThirdAct.rooms.length,
    );
    if (run.stage != run.lastStage || run.realm != null) run.thirdRoom = 0;
    run._bossRush = _LiteBossRush.read(json['bossRush']);
    run._restoreBossDefeats(json['bossDefeats']);
    run._restoreEyeSymbols(json);
    run._restoreSecretFrame(json['secret']);
    if (json['iceChill'] case final Map chill when run.inFrozenBiome) {
      for (final id in [0, ...run.coopFighters.map((fighter) => fighter.id)]) {
        final remaining = _num(chill[id.toString()]);
        if (remaining.isFinite && remaining > 0) {
          run._iceChill[id] = min(3, remaining);
        }
      }
    }
    if (run.inSecretAct) run._prepareRoutedFloor();
    run._restoreThirdSideRoute(json);
    if (run._inCloudWeatherRoom) {
      run._cloudWeather = _LiteCloudWeatherState.read(
        json['cloudWeather'],
        run._existingCloudShelters,
      );
    }
    run._thirdMarketGenerated = json['thirdMarket'] == true &&
        !run.inSecretAct && run._farBossChamber &&
        LiteThirdAct._thirdMarketSites.containsKey(run.thirdRoom) &&
        (run.thirdRoom != 5 || run.hasSunkenGallery);
    if (run.inThirdAct && run.thirdRoom == LiteThirdAct.rooms.length) {
      for (final enemy in run.enemies.where(
        (unit) => unit.kind == LiteEnemyKind.aerovyr,
      )) {
        enemy.chamberSeat = null;
        enemy.chamberWarning = null;
      }
    }
    run._claimedWell = json['claimedWell'] is String
        ? json['claimedWell'] as String
        : null;
    run.stageClear = json['stageClear'] == true;
    run.eliteDefeated = json['eliteDefeated'] == true;
    run.dead = json['dead'] == true;
    run.victorious =
        json['victorious'] == true &&
        run.isFinalFloor &&
        !run.dead &&
        (run.inSecretAct
            ? run.secretDepth == LiteSecretAct.stageCount &&
                  run.achievements.contains(LiteSecretAct.completionKey)
            : !run.inThirdAct || run.thirdRoom == LiteThirdAct.rooms.length);
    run._finalBossDefeated =
        json['finalBossDefeated'] == true || run.victorious;
    run._mappedFloor = json['mappedFloor'] == run.inputArena
        ? run.inputArena
        : null;
    run._restoreFloorWings(json['floorWings']);
    run._nextId = _int(json['nextId']);
    run._restoreInventoryDrops(json['inventoryDrops']);
    run._restorePosteaOrganization(json['posteaOrganization']);
    run._mappedSectors = _int(json['mappedSectors'])
        .clamp(0, run._allMappedSectors);
    run._restoreFloorExploration(json);
    run._restoreClownHammers(json['clownHammer']);
    if (run.hasFloorMap && json['mapPoint'] is List) {
      run.markMapPoint(_point(json['mapPoint']));
    }
    if (json['baghestArena'] == run.inputArena) {
      run._baghestEncounter = run.inputArena;
      if (json['grips'] case final Map grips) {
        for (final id in [
          0,
          ...run.coopFighters.map((fighter) => fighter.id),
        ]) {
          final count = _int(grips[id.toString()]).clamp(0, 5);
          if (count > 0) run._redGrips[id] = count;
        }
      }
    }
    run.shopOpen = json['shopOpen'] == true && run.canOpenShop;
    run.restUsed = json['restUsed'] == true;
    run._eliteReleased = json['eliteReleased'] == true;
    if (legacyCampaign && !run.dead) {
      if (run.isFinalFloor) {
        run.stageClear = false;
        run.shopOpen = false;
      }
      if (!run.stageClear &&
          (run.encounter == LiteEncounter.boss ||
              run.encounter == LiteEncounter.finalBoss)) {
        run._eliteReleased = false;
      }
    } else if (!run.finished && json['activeBeam'] is Map<String, dynamic>) {
      run._activeBeam = LiteBeam._read(
        json['activeBeam'] as Map<String, dynamic>,
        run.obstacles,
      );
    }
    run._allyTradeRevision = max(0, _int(json['allyTradeRevision']));
    run._rarePetSold = json['rarePetSold'] == true;
    for (final frame in _list(json['allyTrades']).take(maxCoopPlayers)) {
      if (LiteAllyTrade._read(frame) case final trade?) {
        run._allyTrades.add(trade);
        run._nextId = max(run._nextId, trade.id + 1);
      }
    }
    run._attackCooldown = _num(json['attackCooldown']);
    run._windup = _num(json['windup']);
    run._weaponReleasedAt = _readArenaPoseTime(json['weaponReleasedAt']);
    run._rescuedAt = _readArenaPoseTime(json['rescuedAt']);
    run._secondBladeReleasedAt = _readArenaPoseTime(
      json['secondBladeReleasedAt'],
    );
    run._invulnerability = _num(json['invulnerability']);
    run._hitProtectionRemaining = _num(json['hitProtectionRemaining'])
        .clamp(0.0, lifeHitProtection);
    run._clashRemaining = _num(json['clashRemaining'])
        .clamp(0.0, clashDashDuration);
    run._burstTime = _num(json['burstTime']);
    run._burstSpeed = _num(json['burstSpeed']);
    run._dashCooldown = _num(json['dashCooldown']);
    run._block.restore(json['blockWear']);
    run._block.exposedFor = _num(json['blockExposedFor']).clamp(0.0, 1.0);
    run._block.restoreEffects(json['blockEffects']);
    run._block.held = json['blocking'] == true;
    run._openCombatRooms.clear();
    if (json['openCombatRooms'] case final List<dynamic> rooms) {
      run._openCombatRooms.addAll(rooms.whereType<String>());
    }
    run._openUsedInRoom = _int(json['openUsedInRoom'])
        .clamp(0, run._openCombatRooms.length);
    run._openCooldown = _num(json['openCooldown']).clamp(0.0, openRecovery);
    run._bandit.restore(json['banditSkills']);
    run._dodgeRecharge = _num(json['dodgeRecharge']);
    run._springCooldown = _num(json['springCooldown']);
    run._chakramRecovery = _num(json['chakramRecovery']).clamp(0, .30);
    run._staffCooldown = _num(json['staffCooldown'])
        .clamp(0, staffShockInterval);
    run._bombCooldown = _num(json['bombCooldown']).clamp(0.0, 5.5);
    run._springPose = _num(json['springPose']);
    run._scrollCooldown = _num(json['scrollCooldown']);
    run._burstDirection = _point(json['burstDirection']);
    run._strikeDirection = _point(json['strikeDirection']);
    run._lastMove = _point(json['lastMove']);
    run._restorePadFrames(json['padDashes']);
    run._provokedRooms.addAll(
      _natureRooms(json['provokedRooms'], run.visibleCampaignFloor),
    );
    run._nature.restore(json['motherNature'], run);
    run.message = json['message'] as String? ?? '';
    run._banditEscape = _BanditEscape.read(json['banditEscape']);
    run._restoreFayrekFlights(json['fayrekFlights']);
    run._banditHunt.restore(json['banditHunt'], run.stage, run.coopFighters);
    for (final enemy in run.enemies) {
      enemy._banditWarden = enemy.id == run._banditEscape?.warden;
    }
    run._restoreFloorTreasures(json);
    run._restoreBriganteTrapRescues(json['briganteTrapRescues']);
    run._restoreLooseProps(json);
    run._repairLegacySecretPlacements(json['secret']);
    run._restoreGhosts(json['ghosts']);
    run._ghostVictories.addAll(
      _list(json['ghostVictories'])
          .whereType<String>()
          .where(run._validGhostVictoryKey)
          .take(2048),
    );
    for (final row in _list(json['ghostProfileVictories']).take(maxCoopPlayers)) {
      if (row case [final int actor, final List<Object?> keys]) {
        final fighter = run._coopFighterById(actor);
        if (actor == 0 || fighter != null) {
          run.restoreProfileGhostVictories(keys.whereType<String>(), fighter);
        }
      }
    }
    run._restoreGhostPossessions(json['ghostPossessions']);
    run._restoreExpansionArenas(json['expansionArenas']);
    run._annexArena = _LiteAnnexArenaState.read(
      json['annexArena'],
      run.inputArena,
    );
    run._restoreRevivalEye(json['revivalEyeUsed']);
    run._restoreSight(json['humanSight']);
    run._assassinStealth.restore(json['assassinStealth'], run.coopFighters);
    run._alertSignals.restore(json['alertSignals'], run.time, run.inputArena);
    run._restoreTct(json['tctMatch'], json['tctRound']);
    // Infer only once the arena is restored. Older disk checkpoints have an
    // enemy source, but a rifle sprite alone cannot identify a bandit.
    final legacyCaptureAllowed = run._tctMatch == null &&
        !run.finished &&
        run._canBanditCapture();
    Map<int, String>? legacyBanditSources;
    load(run.projectiles, json['projectiles'], (shot) {
      final source = shot['enemySource'];
      String? expectedKind;
      if (legacyCaptureAllowed &&
          shot['fromEnemy'] == true &&
          source is int &&
          !shot.containsKey('banditCapture')) {
        final sources = legacyBanditSources ??= {
          for (final enemy in run.enemies)
            if (LiteProjectile._banditCaptureKinds[enemy.kind] case final kind?)
              enemy.id: kind.name,
        };
        expectedKind = sources[source];
      }
      final capture = expectedKind != null && shot['kind'] == expectedKind;
      return LiteProjectile._read(shot, legacyBanditCapture: capture);
    });
    run._restoreDustAwards(json);
    run._restoreStareyes(json['stareyesWaves']);
    if (run._tctMatch case final match?
        when json['tctFoodGuardSpent'] is List) {
      run._tctFoodGuardSpent.addAll(
        (json['tctFoodGuardSpent'] as List).whereType<String>().where(
          match.slots.contains,
        ),
      );
    }
    run._restoreTctCompanions(json['tctCompanions']);
    run._restoreTctMercenaryGuards();
    run._restoreTctCompanionFields();
    run._restoreTctCompanionConditions(json['tctCompanionConditions']);
    run._restoreTctMarket(
      json['tctPotionsUsed'],
      hostBlock: json['blockWear'],
      fighterFrames: json['fighters'],
    );
    if (run.explorationRoutes) {
      for (final enemy in run.enemies) {
        if (!run.isFloorMimic(enemy)) {
          run._setEnemyPerception(enemy, restoring: true);
        }
      }
    }
    run._restoreBossFloorSkull(json['bossFloorSkull']);
    run._restoreIrideHealing(json['irideHealing']);
    run._discardDropsFromAbandonedRooms();
    if (!fromCoopFrame) run._recoverStrandedVeyrthEchoes(checkAccess: true);
    run._repairInventoryDropsUnderAmphorae();
    if (json['secretRoomSuppressed'] != true) {
      run._placeSecretRoom(refreshRadar: false);
    }
    run._refreshSecretRadar(legacyOnly: true);
    return run;
  }
}

// Park–Miller uses a product below 2^53, so JavaScript and native builds
// produce the same sequence without relying on platform Random internals.
class _LiteRandom {
  _LiteRandom(int seed) : state = seed % (_modulus - 1) + 1;

  static const _modulus = 2147483647;
  int state;

  void restore(Object? saved) {
    // Zero is an absorbing state. If the cursor is invalid, retain the
    // deterministic state obtained while initializing this run from its seed.
    if (saved is num && saved > 0 && saved < _modulus) {
      final cursor = saved.toInt();
      if (cursor == saved) state = cursor;
    }
  }

  double nextDouble() {
    state = (state * 48271) % _modulus;
    return state / _modulus;
  }

  int nextInt(int max) => (nextDouble() * max).floor();
}

double? _readArenaPoseTime(Object? raw) =>
    raw is num && raw.isFinite && raw >= 0 ? raw.toDouble() : null;

double? _arenaPoseAge(double? started, double now, double duration) {
  if (started == null) return null;
  final age = now - started;
  return age >= 0 && age < duration ? age : null;
}

double _square(num value) => (value * value).toDouble();
double _num(Object? value, [double fallback = 0]) =>
    value is num && value.isFinite ? value.toDouble() : fallback;
int _int(Object? value, [int fallback = 0]) =>
    value is num && value.isFinite ? value.toInt() : fallback;
List<dynamic> _list(Object? value) => value is List ? value : const [];
List<double> _savePoint(Point<double> p) => [p.x, p.y];
Point<double> _point(Object? value) => value is List && value.length == 2
    ? Point(_num(value[0]), _num(value[1]))
    : const Point(0, 0);
T _enum<T extends Enum>(List<T> values, Object? name, T fallback) =>
    values.where((item) => item.name == name).firstOrNull ?? fallback;
