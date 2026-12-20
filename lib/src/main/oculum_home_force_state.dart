part of '../../main.dart';

@visibleForTesting
bool oculumCombatAshTriggersCheck(int ash) => ash >= 6 && ash % 3 == 0;

@visibleForTesting
bool oculumCombatAshCausesUnconscious({
  required int ash,
  required int percentileRoll,
}) => ash >= 12 && percentileRoll == 0;

// ignore_for_file: invalid_use_of_protected_member

class _StatoForzaDef {
  const _StatoForzaDef({
    required this.id,
    required this.nameIt,
    required this.nameEn,
    required this.descriptionIt,
    required this.descriptionEn,
    required this.weight,
  });

  final String id;
  final String nameIt;
  final String nameEn;
  final String descriptionIt;
  final String descriptionEn;
  final int weight;
}

enum OculumExplosionAftermath { oculumRollPenalty, ashOne, ashThree }

OculumExplosionAftermath oculumExplosionAftermathForRoll(int roll) {
  final value = roll.clamp(0, 100).toInt();
  if (value < 56) return OculumExplosionAftermath.oculumRollPenalty;
  if (value < 92) return OculumExplosionAftermath.ashOne;
  return OculumExplosionAftermath.ashThree;
}

extension _OculumHomeForceState on _OculumHomePageState {
  List<_StatoForzaDef> statoForzaDefs() => const [
    _StatoForzaDef(
      id: 'niente',
      nameIt: 'Niente',
      nameEn: 'Nothing',
      descriptionIt: 'Non accade nulla: il corpo non trova una scintilla.',
      descriptionEn: 'Nothing happens: the body finds no spark.',
      weight: 24,
    ),
    _StatoForzaDef(
      id: 'stanchezza',
      nameIt: 'Stanchezza',
      nameEn: 'Exhaustion',
      descriptionIt:
          '-2 ai tiri per colpire e difendersi, -5 - livello - grado ai danni.',
      descriptionEn:
          '-2 to attack and defense rolls, -5 - level - grade to damage.',
      weight: 16,
    ),
    _StatoForzaDef(
      id: 'occhi_attenti',
      nameIt: 'Occhi Attenti',
      nameEn: 'Sharp Eyes',
      descriptionIt: '+5 + livello + grado ai tiri di attacco e difesa.',
      descriptionEn: '+5 + level + grade to attack and defense rolls.',
      weight: 14,
    ),
    _StatoForzaDef(
      id: 'adrenalina',
      nameIt: 'Adrenalina',
      nameEn: 'Adrenaline',
      descriptionIt:
          'Ottieni 1 Reazione veloce e +5 + livello + grado iniziativa.',
      descriptionEn: 'Gain 1 fast Reaction and +5 + level + grade initiative.',
      weight: 12,
    ),
    _StatoForzaDef(
      id: 'corpo_non_mollare',
      nameIt: 'Corpo non Mollare',
      nameEn: 'Body, Do Not Give Up',
      descriptionIt:
          '+20 + livello + grado HP temporanei, +3 Volonta e +2 Materia.',
      descriptionEn:
          '+20 + level + grade temporary HP, +3 Will and +2 Materia.',
      weight: 10,
    ),
    _StatoForzaDef(
      id: 'esplosione_oculum',
      nameIt: 'Esplosione di Oculum',
      nameEn: 'Oculum Burst',
      descriptionIt:
          '+25 HP, Oculum pari alla vita anche oltre il massimo, danni pari a livello + grado e difesa pari alla meta di livello + grado. Dura almeno 9 tiri.',
      descriptionEn:
          '+25 HP, Oculum equal to life even above the maximum, damage equal to level + grade and defense equal to half level + grade. Lasts at least 9 rolls.',
      weight: 8,
    ),
    _StatoForzaDef(
      id: 'potenza_nucleo',
      nameIt: 'Potenza del nucleo',
      nameEn: 'Core Power',
      descriptionIt:
          '+50 integrita temporanea a ogni Nucleo, anche oltre il massimo. Finché non ottieni +100% danni, l’Integrità persa dona Oculum: Facile 3/10, Normale 1/10, Difficile 1/20, Oculum 1/30. Riserva esaurita: +50% danni; Nucleo distrutto: +100%, fino al riposo lungo.',
      descriptionEn:
          '+50 temporary integrity to every Core, even above its maximum. Until +100% damage is reached, lost Integrity grants Oculum: Easy 3/10, Normal 1/10, Hard 1/20, Oculum 1/30. Spent reserve: +50% damage; broken Core: +100%, until the next long rest.',
      weight: 6,
    ),
    _StatoForzaDef(
      id: 'azzeramento_vulnerabilita',
      nameIt: 'Azzeramento delle vulnerabilita',
      nameEn: 'Vulnerability Reset',
      descriptionIt:
          'Resistenza ai colpi, rimozione dei malus temporanei negativi, di tutte le condizioni negative e della Cenere accumulata.',
      descriptionEn:
          'Resistance to hits, removal of negative temporary penalties, all negative conditions and accumulated Ash.',
      weight: 6,
    ),
    _StatoForzaDef(
      id: 'tenacia',
      nameIt: 'Tenacia',
      nameEn: 'Tenacity',
      descriptionIt:
          'Rimuove immediatamente tutti i malus temporanei e tutte le condizioni negative, poi applica Rigenerazione per 3 turni.',
      descriptionEn:
          'Immediately removes all temporary penalties and all negative conditions, then applies Regeneration for 3 turns.',
      weight: 6,
    ),
    _StatoForzaDef(
      id: 'ricordo_vitale',
      nameIt: 'Ricordo vitale',
      nameEn: 'Vital Memory',
      descriptionIt:
          'Molto raro: recuperi il 75% della Vita massima e ottieni Ricordo Vitale per 9 tuoi turni. La cura non viene sottratta alla scadenza.',
      descriptionEn:
          'Very rare: restore 75% of maximum HP and gain Vital Memory for 9 personal turns. Healing is retained after expiry.',
      weight: 1,
    ),
    _StatoForzaDef(
      id: 'duecento_percento',
      nameIt: '200%',
      nameEn: '200%',
      descriptionIt:
          'Raddoppia Resilienza, Volontà, Materia e Oculum per 3 tuoi turni, usando i valori all’attivazione. Non accumulabile. La scadenza non può ucciderti.',
      descriptionEn:
          'Doubles Resilience, Will, Matter and Oculum for 3 personal turns, using activation values. Does not stack. Expiry cannot kill you.',
      weight: 3,
    ),
    _StatoForzaDef(
      id: 'vero_bruciore_anima',
      nameIt: 'Vero Bruciore dell Anima',
      nameEn: 'True Soul Burn',
      descriptionIt:
          'Richiede Resilienza in Fiamme II. A fine turno consuma il 5% di Oculum e Integrita di ogni Art (minimo 1), poi converte la spesa in HP, HP temporanei, Volonta e Materia potenziati.',
      descriptionEn:
          'Requires Resilience Ablaze II. At end of turn it spends 5% of Oculum and each Art Integrity (minimum 1), then converts the cost into empowered HP, Will and Matter; excess HP becomes temporary.',
      weight: 0,
    ),
  ];

  bool puoAttivareVeroBrucioreAnima() {
    return oculumCanMaintainTrueSoulBurn(activeConditions);
  }

  _StatoForzaDef statoForzaDef(String id) {
    return statoForzaDefs().firstWhere(
      (def) => def.id == id,
      orElse: () => statoForzaDefs().first,
    );
  }

  int statoForzaLivelloGrado() {
    return max(0, leggiNumero(livelloController)) +
        max(0, leggiNumero(gradoController));
  }

  bool statoForzaRimuoveMalus() {
    return statoForzaAttivo == 'azzeramento_vulnerabilita';
  }

  int nucleoPotenzaMoltiplicatoreDanniPercentuale() {
    return nucleoPotenzaBonusDanniPercentuale.clamp(0, 100).toInt();
  }

  int applicaBonusDanniPotenzaNucleo(int damage) {
    final bonus = nucleoPotenzaMoltiplicatoreDanniPercentuale();
    if (damage <= 0 || bonus <= 0) return damage;
    return (damage * (100 + bonus) / 100).ceil();
  }

  ({int threshold, int oculum}) nucleoPotenzaRicompensaProfilo() {
    return switch (normalizedCampaignDifficulty()) {
      'facile' => (threshold: 10, oculum: 3),
      'difficile' => (threshold: 20, oculum: 1),
      'oculum' => (threshold: 30, oculum: 1),
      _ => (threshold: 10, oculum: 1),
    };
  }

  bool nucleoPotenzaStaTracciandoIntegrita() {
    return nucleoPotenzaBonusDanniPercentuale < 100 &&
        (statoForzaAttivo == 'potenza_nucleo' ||
            nucleoPotenzaBonusDanniPercentuale > 0 ||
            arti.any((art) => art.bonusIntegritaNucleoTemporaneo > 0));
  }

  void registraIntegritaPersaPotenzaNucleo(int amount) {
    if (amount <= 0 || !nucleoPotenzaStaTracciandoIntegrita()) return;
    final profile = nucleoPotenzaRicompensaProfilo();
    final previous = nucleoPotenzaIntegritaPersa;
    final next = previous + amount;
    nucleoPotenzaIntegritaPersa = next;
    final milestones =
        next ~/ profile.threshold - previous ~/ profile.threshold;
    if (milestones <= 0) {
      programmaSalvataggio();
      return;
    }
    final requested = milestones * profile.oculum;
    final gained = addOculum(requested, scheduleSave: false);
    aggiungiLog(
      t(
        'Potenza del nucleo: $amount Integrità persa ($next/${profile.threshold} nel conteggio). +$gained Oculum per ${milestones == 1 ? '1 soglia raggiunta' : '$milestones soglie raggiunte'}.',
        'Core Power: $amount Integrity lost ($next/${profile.threshold} tracked). +$gained Oculum for $milestones milestone${milestones == 1 ? '' : 's'} reached.',
      ),
    );
    programmaSalvataggio();
  }

  List<int> rimuoviPotenzaNucleoTemporanea() {
    final changed = <int>[];
    for (var i = 0; i < arti.length; i++) {
      final art = arti[i];
      final residuo = max(0, art.bonusIntegritaNucleoTemporaneo);
      if (residuo <= 0) continue;
      art.integritaCorrente = max(0, art.integritaCorrente - residuo);
      art.bonusIntegritaNucleoTemporaneo = 0;
      changed.add(i);
    }
    nucleoPotenzaBonusDanniPercentuale = 0;
    nucleoPotenzaIntegritaPersa = 0;
    return changed;
  }

  int sogliaStatoForzaHp() {
    return max(1, (maxHp() / 4).ceil());
  }

  int statoForzaQuickBonus(String key) {
    final livelloGrado = statoForzaLivelloGrado();
    final postExplosionPenalty = key == 'tiro_oculum'
        ? malusTiriOculumPostEsplosione
        : 0;
    switch (statoForzaAttivo) {
      case 'corpo_non_mollare':
        if (key == 'volonta') return postExplosionPenalty + 3;
        if (key == 'materia') return postExplosionPenalty + 2;
        return postExplosionPenalty;
      case 'occhi_attenti':
        if (key == 'tiro_attacco' || key == 'tiro_difesa') {
          return postExplosionPenalty + 5 + livelloGrado;
        }
        return postExplosionPenalty;
      case 'esplosione_oculum':
        if (key == 'danni') return postExplosionPenalty + livelloGrado;
        if (key == 'difesa') {
          return postExplosionPenalty + (livelloGrado / 2).ceil();
        }
        return postExplosionPenalty;
      case 'adrenalina':
        if (key == 'reazione_veloce') return postExplosionPenalty + 1;
        if (key == 'iniziativa') return postExplosionPenalty + 5 + livelloGrado;
        return postExplosionPenalty;
      case 'stanchezza':
        if (key == 'tiro_attacco' || key == 'tiro_difesa') {
          return postExplosionPenalty - 2;
        }
        if (key == 'danni') return postExplosionPenalty - 5 - livelloGrado;
        return postExplosionPenalty;
      default:
        return postExplosionPenalty;
    }
  }

  String statoForzaNomeAttivo() {
    if (statoForzaAttivo.trim().isEmpty) {
      return t('Nessuno stato di forza attivo', 'No force state active');
    }
    final def = statoForzaDef(statoForzaAttivo);
    return t(def.nameIt, def.nameEn);
  }

  String statoForzaDescrizioneAttiva() {
    if (statoForzaAttivo.trim().isEmpty) {
      return t(
        'Si tira quando gli HP scendono a un quarto o meno del massimo.',
        'Rolled when HP drop to one quarter or less of the maximum.',
      );
    }
    final def = statoForzaDef(statoForzaAttivo);
    return t(def.descriptionIt, def.descriptionEn);
  }

  _StatoForzaDef pescaStatoForza() {
    final defs = statoForzaDefs();
    final totalWeight = defs.fold<int>(0, (sum, def) => sum + def.weight);
    var roll = Random().nextInt(max(1, totalWeight));
    for (final def in defs) {
      if (roll < def.weight) return def;
      roll -= def.weight;
    }
    return defs.first;
  }

  String applicaEffettoImmediatoStatoForza(String id) {
    final livelloGrado = statoForzaLivelloGrado();
    switch (id) {
      case 'ricordo_vitale':
        if (activeStructuredEffects.any(
          (e) => e['source'] == 'Stato di Forza: Ricordo vitale',
        )) {
          return 'Già attivo: nessuna cura aggiuntiva.';
        }
        final recovered = (maxHp() * 3 / 4).ceil();
        currentHpController.text = min(
          maxHp(),
          hpCorrenti() + recovered,
        ).toString();
        applyCondition(
          'ricordo_vitale',
          duration: 9,
          source: 'Stato di Forza: Ricordo vitale',
        );
        activeStructuredEffects.add({
          'source': 'Stato di Forza: Ricordo vitale',
          'target': 'durata_stato',
          'type': 'bonus',
          'value': 0,
          'remaining': 9,
          'unit': 'turni',
        });
        invalidateDerivedDataCaches();
        return 'Cura +$recovered HP, entro il massimo. Ricordo Vitale: 9 turni personali.';
      case 'duecento_percento':
        if (activeStructuredEffects.any(
          (e) => e['source'] == 'Stato di Forza: 200%',
        )) {
          return '200% già attivo.';
        }
        final values = {
          'resilienza': resilienzaTotale(),
          'volonta': volontaTotale(),
          'materia': materiaTotale(),
          'oculum': oculumTotale(),
        };
        for (final entry in values.entries) {
          activeStructuredEffects.add({
            'source': 'Stato di Forza: 200%',
            'target': entry.key,
            'type': 'bonus',
            'value': max(0, entry.value),
            'remaining': 3,
            'unit': 'turni',
          });
        }
        invalidateDerivedDataCaches();
        return 'Statistiche raddoppiate per 3 turni personali.';
      case 'corpo_non_mollare':
        final hpTempBonus = 20 + livelloGrado;
        final hpTempPrima = hpTemp();
        impostaHpTempTotali(
          min(oculumTemporaryHpLimit, hpTempPrima + hpTempBonus),
        );
        final hpTempApplicati = hpTemp() - hpTempPrima;
        return t(
          '+$hpTempApplicati HP temporanei applicati (massimo $oculumTemporaryHpLimit).',
          '+$hpTempApplicati temporary HP applied (maximum $oculumTemporaryHpLimit).',
        );
      case 'potenza_nucleo':
        final isFreshPower =
            nucleoPotenzaBonusDanniPercentuale == 0 &&
            !arti.any((art) => art.bonusIntegritaNucleoTemporaneo > 0);
        if (isFreshPower) nucleoPotenzaIntegritaPersa = 0;
        final boosted = <String>[];
        for (var i = 0; i < arti.length; i++) {
          final art = arti[i];
          if (!art.sbloccata) continue;
          ensureArtIntegrityValue(i);
          if (art.bonusIntegritaNucleoTemporaneo > 0) continue;
          art.integritaCorrente += 50;
          art.bonusIntegritaNucleoTemporaneo = 50;
          boosted.add(art.nome.trim().isEmpty ? 'Art ${i + 1}' : art.nome);
          notifyArtIntegrityChanged(i);
        }
        if (boosted.isNotEmpty) {
          scheduleArtIntegritySave(<int>[
            for (var i = 0; i < arti.length; i++)
              if (arti[i].sbloccata &&
                  arti[i].bonusIntegritaNucleoTemporaneo > 0)
                i,
          ]);
        }
        return t(
          '+50 integrita temporanea al Nucleo di ${boosted.isEmpty ? 'nessuna Art disponibile' : boosted.join(', ')}. Può superare il massimo e dura fino al riposo lungo.',
          '+50 temporary integrity to the Core of ${boosted.isEmpty ? 'no available Art' : boosted.join(', ')}. It can exceed the maximum and lasts until the next long rest.',
        );
      case 'esplosione_oculum':
        final prima = hpCorrenti();
        final hpDopo = min(maxHp(), prima + 25);
        currentHpController.text = hpDopo.toString();
        addOculum(max(0, hpDopo - oculumTotale()), scheduleSave: false);
        final oculumDopo = oculumTotale();
        statoForzaTiriRimanenti = max(statoForzaTiriRimanenti, 9);
        return t(
          '+25 HP applicati. Oculum attuale portato a $oculumDopo entro il limite temporaneo della difficolta.',
          '+25 HP applied. Current Oculum raised to $oculumDopo within the difficulty temporary limit.',
        );
      case 'azzeramento_vulnerabilita':
        tempResilienza = max(0, tempResilienza);
        tempVolonta = max(0, tempVolonta);
        tempMateria = max(0, tempMateria);
        tempOculum = max(0, tempOculum);
        cenereController.text = '0';
        cenereSvenimentoUltimoControllo = 0;
        final condizioniRimosse =
            removeNegativeConditionsForVulnerabilityReset();
        return t(
          'Malus temporanei negativi rimossi, $condizioniRimosse condizioni negative eliminate e Cenere azzerata.',
          'Negative temporary penalties removed, $condizioniRimosse negative conditions cleared and Ash reset.',
        );
      case 'tenacia':
        tempResilienza = max(0, tempResilienza);
        tempVolonta = max(0, tempVolonta);
        tempMateria = max(0, tempMateria);
        tempOculum = max(0, tempOculum);
        malusTiriOculumPostEsplosione = 0;
        final condizioniRimosse =
            removeNegativeConditionsForVulnerabilityReset();
        final regenerationApplied = applyCondition(
          'rigenerazione',
          stage: 1,
          duration: 3,
          source: t('Stato di Forza: Tenacia', 'Force State: Tenacity'),
        );
        return t(
          'Tenacia: malus temporanei rimossi, $condizioniRimosse condizioni negative eliminate${regenerationApplied ? ' e Rigenerazione applicata per 3 turni' : ''}.',
          'Tenacity: temporary penalties removed, $condizioniRimosse negative conditions cleared${regenerationApplied ? ' and Regeneration applied for 3 turns' : ''}.',
        );
      case 'vero_bruciore_anima':
        final gains = <String>[];
        for (final key in const <String>[
          'resilienza',
          'volonta',
          'materia',
          'oculum',
        ]) {
          final bonus = max(1, (statMassimo(key) * .15).floor());
          switch (key) {
            case 'resilienza':
              tempResilienza += bonus;
              rimarginaHpDaAumentoResilienza(bonus);
              break;
            case 'volonta':
              tempVolonta += bonus;
              break;
            case 'materia':
              tempMateria += bonus;
              break;
            case 'oculum':
              tempOculum += bonus;
              break;
          }
          gains.add('${key.toUpperCase()} +$bonus');
        }
        invalidateDerivedDataCaches();
        notifyOculumResourceChanged();
        return t(
          'Apertura del nucleo eseguita, le fiamme si iniziano a creare, presto inizierai a consumare Oculum e riceverne vantaggi. ${gains.join(', ')} temporanei (+15%).',
          'Core opening executed, the flames begin to form; soon you will consume Oculum and receive its benefits. Temporary ${gains.join(', ')} (+15%).',
        );
      default:
        return '';
    }
  }

  String applicaEsitoFineEsplosioneOculum() {
    final outcome = oculumExplosionAftermathForRoll(Random().nextInt(101));
    switch (outcome) {
      case OculumExplosionAftermath.oculumRollPenalty:
        malusTiriOculumPostEsplosione = -1;
        return t(
          'Fine Esplosione di Oculum: -1 ai tiri Oculum fino al prossimo riposo breve o lungo.',
          'Oculum Burst ended: -1 to Oculum rolls until the next short or long rest.',
        );
      case OculumExplosionAftermath.ashOne:
        final svenimento = modificaCenereControllata(1);
        return t(
          'Fine Esplosione di Oculum: +1 Cenere.${svenimento == null ? '' : '\n$svenimento'}',
          'Oculum Burst ended: +1 Ash.${svenimento == null ? '' : '\n$svenimento'}',
        );
      case OculumExplosionAftermath.ashThree:
        final svenimento = modificaCenereControllata(3);
        return t(
          'Fine Esplosione di Oculum: +3 Cenere.${svenimento == null ? '' : '\n$svenimento'}',
          'Oculum Burst ended: +3 Ash.${svenimento == null ? '' : '\n$svenimento'}',
        );
    }
  }

  String terminaStatoForzaAttivo({
    bool applicaEsitoEsplosione = true,
    bool potenzaNucleoTerminataNaturalmente = false,
  }) {
    final active = statoForzaAttivo;
    final hpBeforeBuffRemoval = hpCorrenti();
    if (active == 'ricordo_vitale' || active == 'duecento_percento') {
      final source = active == 'ricordo_vitale'
          ? 'Stato di Forza: Ricordo vitale'
          : 'Stato di Forza: 200%';
      activeStructuredEffects.removeWhere((e) => e['source'] == source);
      if (active == 'ricordo_vitale') {
        final condition = getCondition('ricordo_vitale');
        if (condition?.source == source) {
          removeCondition(condition!, force: true);
        }
      }
    }
    statoForzaAttivo = '';
    invalidateDerivedDataCaches();
    preserveLivingHpAfterBuffRemoval(hpBeforeBuffRemoval);
    statoForzaPronto = true;
    statoForzaTiriRimanenti = 0;
    if (active == 'esplosione_oculum' && applicaEsitoEsplosione) {
      return applicaEsitoFineEsplosioneOculum();
    }
    if (active == 'potenza_nucleo' && potenzaNucleoTerminataNaturalmente) {
      if (nucleoPotenzaBonusDanniPercentuale >= 100) return '';
      nucleoPotenzaBonusDanniPercentuale = max(
        50,
        nucleoPotenzaBonusDanniPercentuale,
      );
      return t(
        'Ti svegli con un potere dentro di te momentaneamente maggiore.',
        'You wake with a power inside you that is temporarily greater.',
      );
    }
    return '';
  }

  String registraTiroStatoForza() {
    if (statoForzaAttivo != 'esplosione_oculum' ||
        statoForzaTiriRimanenti <= 0) {
      return '';
    }

    statoForzaTiriRimanenti = max(0, statoForzaTiriRimanenti - 1);
    if (statoForzaTiriRimanenti > 0) return '';

    if (hpCorrenti() > sogliaStatoForzaHp()) {
      final finale = terminaStatoForzaAttivo();
      return finale.isEmpty ? '' : '\n$finale';
    }

    return '';
  }

  List<int> svenimentoCenereDadi() => const [
    120,
    100,
    90,
    80,
    72,
    70,
    60,
    50,
    48,
    40,
    36,
    34,
    32,
    30,
    28,
    26,
    24,
    22,
    20,
    18,
    16,
    14,
    12,
    10,
    9,
    8,
    7,
    6,
    5,
    4,
    3,
    2,
  ];

  int dadoSvenimentoCenere(int cenere) {
    final dice = svenimentoCenereDadi();
    final index = (cenere - 3).clamp(0, dice.length - 1).toInt();
    return dice[index];
  }

  int difficoltaSvenimentoCenere(int cenere) => 20 + max(0, cenere) * 3;

  int bonusSvenimentoCenere() {
    return ((resilienzaTotale() ~/ 3) +
            max(0, leggiNumero(livelloController)) +
            max(0, leggiNumero(gradoController)) * 6 +
            malusFaticaTiri())
        .toInt();
  }

  String? impostaCenereControllata(
    int value, {
    int? precedente,
    bool controllaSvenimento = true,
  }) {
    final before = max(0, precedente ?? leggiNumero(cenereController));
    final next = max(0, value);
    final effectiveBefore = before + worldNeedAsh();
    final effectiveNext = next + worldNeedAsh();
    final penaltyBefore = oculumFatigueRollPenalty(
      ash: effectiveBefore,
      grade: leggiNumero(gradoController),
      suppressPenalty: statoForzaRimuoveMalus(),
    );
    cenereController.text = next.toString();
    if (next != before) {
      final penaltyAfter = oculumFatigueRollPenalty(
        ash: effectiveNext,
        grade: leggiNumero(gradoController),
        suppressPenalty: statoForzaRimuoveMalus(),
      );
      final threshold = sogliaFaticaSenzaMalus();
      aggiungiLog(
        'Cenere ${next > before ? '+' : ''}${next - before}: $before → $next. '
        'Malus ai tiri ${penaltyBefore == penaltyAfter ? 'invariato ($penaltyAfter)' : '$penaltyBefore → $penaltyAfter'}; '
        'soglia senza malus $threshold. Il nuovo malus decorre dal turno $playerReportedTurn; non sottrae statistiche attuali.',
      );
    }
    if (effectiveNext < 3) {
      cenereSvenimentoUltimoControllo = effectiveNext;
      if (personaggioSvenuto) {
        personaggioSvenuto = false;
      }
      return null;
    }
    if (!controllaSvenimento || next <= before) {
      cenereSvenimentoUltimoControllo = max(
        cenereSvenimentoUltimoControllo,
        effectiveNext,
      );
      return null;
    }
    return controllaSvenimentoPerCenere(effectiveBefore, effectiveNext);
  }

  String? modificaCenereControllata(
    int delta, {
    bool controllaSvenimento = true,
  }) {
    final before = max(0, leggiNumero(cenereController));
    return impostaCenereControllata(
      before + delta,
      precedente: before,
      controllaSvenimento: controllaSvenimento,
    );
  }

  String? controllaCenereModificataManualmente() {
    final current = worldNeedsEffectiveAsh();
    if (current < 3) {
      cenereSvenimentoUltimoControllo = current;
      if (personaggioSvenuto) personaggioSvenuto = false;
      return null;
    }

    if (current < cenereSvenimentoUltimoControllo) {
      cenereSvenimentoUltimoControllo = current;
      return null;
    }

    if (current <= cenereSvenimentoUltimoControllo) return null;
    return controllaSvenimentoPerCenere(
      cenereSvenimentoUltimoControllo,
      current,
    );
  }

  String controllaSvenimentoPerCenere(int previous, int current) {
    var mainMessage = '';
    final start = max(3, previous + 1);
    final random = Random();
    final inCombat = currentCombatIsActive();
    var checkedUntil = current;
    for (var cenere = start; cenere <= current; cenere++) {
      if (inCombat && !oculumCombatAshTriggersCheck(cenere)) {
        checkedUntil = cenere;
        continue;
      }
      if (random.nextInt(100) >= 50) {
        checkedUntil = cenere;
        aggiungiLog(
          '[CENERE] Controllo svenimento saltato (50% dei controlli precedenti).',
        );
        continue;
      }
      final faces = dadoSvenimentoCenere(cenere);
      final roll = random.nextInt(faces) + 1;
      final resilienzaBonus = resilienzaTotale() ~/ 3;
      final livello = max(0, leggiNumero(livelloController));
      final grado = max(0, leggiNumero(gradoController));
      final gradoBonus = grado * 6;
      final cenerePenalty = statoForzaRimuoveMalus() ? 0 : -cenere;
      final total = rollTotalWithCritical(
        roll,
        faces,
        [resilienzaBonus, livello, gradoBonus, cenerePenalty],
        level: livello,
        grade: grado,
      );
      final critical = criticalDieModifier(
        roll,
        faces,
        level: livello,
        grade: grado,
      );
      final difficulty = difficoltaSvenimentoCenere(cenere);
      final success = total > difficulty;
      checkedUntil = cenere;
      mainMessage = success
          ? t(
              'Riesci a non svenire nonostante la fatica, la vista si appanna leggermente.',
              'You manage not to faint despite the fatigue; your vision blurs slightly.',
            )
          : t(
              'Incosciente: la Cenere supera il corpo e la vista si spegne.',
              'Unconscious: the Ash overwhelms the body and vision fades.',
            );
      if (inCombat && !success) {
        if (oculumCombatAshCausesUnconscious(
          ash: cenere,
          percentileRoll: Random.secure().nextInt(100),
        )) {
          mainMessage = t(
            'Incosciente: 1% di collasso dopo una prova di Cenere fallita ad alta fatica.',
            'Unconscious: 1% chance of collapse after a failed high-Ash check.',
          );
          personaggioSvenuto = true;
        } else {
          applyCondition(
            'vista_appannata',
            duration: 1,
            source: 'Cenere in combattimento',
          );
          mainMessage = t(
            'Cedi alla fatica al turno $playerReportedTurn: Vista appannata, -1 ai tiri da adesso fino alla fine del turno.',
            'Fatigue catches up on turn $playerReportedTurn: Blurred vision, -1 to rolls from now until the end of the turn.',
          );
        }
      } else if (!inCombat && !success) {
        personaggioSvenuto = true;
      }
      aggiungiLog(
        t(
          'Controllo Cenere $cenere: 1d$faces=$roll${critical == 0 ? '' : ' ${critical > 0 ? '+' : ''}$critical critico'} + Resilienza/3 $resilienzaBonus + Livello $livello + Grado x6 $gradoBonus ${signedRollPart(cenerePenalty)} Cenere = $total contro $difficulty. $mainMessage',
          'Ash check $cenere: 1d$faces=$roll${critical == 0 ? '' : ' ${critical > 0 ? '+' : ''}$critical critical'} + Resilience/3 $resilienzaBonus + Level $livello + Grade x6 $gradoBonus ${signedRollPart(cenerePenalty)} Ash = $total against $difficulty. $mainMessage',
        ),
      );
      if (!success && personaggioSvenuto) {
        checkedUntil = current;
        break;
      }
    }
    cenereSvenimentoUltimoControllo = max(
      cenereSvenimentoUltimoControllo,
      checkedUntil,
    );
    return mainMessage;
  }

  void svegliaDaSvenimento({bool salva = true}) {
    if (!personaggioSvenuto) return;
    setState(() {
      personaggioSvenuto = false;
      risultato = t(
        'Ti svegli: lo stato Incosciente viene rimosso.',
        'You wake up: the Unconscious state is removed.',
      );
      ultimoEventoRiposo = risultato;
      aggiungiLog(risultato);
    });
    if (salva) programmaSalvataggio();
  }

  void controllaStatoForzaDopoHp() {
    if (friendlyFireDowned || _alreadyCapturedByBandits ||
        oculumCombatConfirmedDeath(hp: hpCorrenti(), deathWounds: feriteMorte)) {
          return;
        }
    if (applicaFaseCapobrancoSeServe()) return;
    final hp = hpCorrenti();
    final soglia = sogliaStatoForzaHp();

    if ((statoForzaAttivo == 'ricordo_vitale' ||
            statoForzaAttivo == 'duecento_percento') &&
        activeStructuredEffects.any(
          (e) => '${e['source']}'.startsWith('Stato di Forza:'),
        )) {
      return;
    }
    if (hp > soglia) {
      if (statoForzaAttivo == 'esplosione_oculum' &&
          statoForzaTiriRimanenti > 0) {
        return;
      }
      if (!statoForzaPronto || statoForzaAttivo.isNotEmpty) {
        setState(() {
          final finale = terminaStatoForzaAttivo(
            potenzaNucleoTerminataNaturalmente: true,
          );
          if (finale.isNotEmpty) {
            risultato = finale;
            ultimoEventoRiposo = risultato;
            aggiungiLog(risultato);
          }
        });
        programmaSalvataggio();
      }
      return;
    }

    if (!statoForzaPronto || statoForzaAttivo.isNotEmpty) return;

    final def = pescaStatoForza();
    setState(() {
      statoForzaPronto = false;
      statoForzaAttivo = def.id;
      statoForzaTiriRimanenti = def.id == 'esplosione_oculum' ? 9 : 0;
      final immediate = applicaEffettoImmediatoStatoForza(def.id);
      risultato = t(
        'Stato di forza attivato: ${t(def.nameIt, def.nameEn)}. ${t(def.descriptionIt, def.descriptionEn)}',
        'Force state activated: ${t(def.nameIt, def.nameEn)}. ${t(def.descriptionIt, def.descriptionEn)}',
      );
      if (immediate.isNotEmpty) risultato += '\n$immediate';
      ultimoEventoRiposo = risultato;
      aggiungiLog(risultato);
    });

    programmaSalvataggio();
    sendRealtimeHpChanged();
  }
}
