part of '../../main.dart';

// ignore_for_file: invalid_use_of_protected_member, unused_element

const _monsterBookCoreStatKeys = [
  'level',
  'resilienza',
  'volonta',
  'materia',
  'oculum',
];

Map<String, String> _editedMonsterResistances(
  String text,
  String originalText,
  Map<String, String> original,
) {
  if (text == originalText) return Map.of(original);
  final entries = <String, String>{};
  // Keep decimal commas in values. A comma before another key=value pair
  // is a separator, as are line breaks and semicolons.
  for (final raw in text.split(RegExp(r'[\r\n;]+|,(?=[^\r\n,;=]+=)'))) {
    final split = raw.indexOf('=');
    if (split < 1) continue;
    final key = raw.substring(0, split).trim();
    final value = raw.substring(split + 1).trim();
    if (key.isNotEmpty) entries[key] = value;
  }
  return entries..removeWhere((_, value) => value.isEmpty);
}

Map<String, int> oculumMonsterBookEditedStats(
  Map<String, int> saved,
  Map<String, String> edited,
) {
  final result = Map<String, int>.of(saved);
  for (final entry in edited.entries) {
    final text = entry.value.trim();
    if (text.isEmpty) {
      result.remove(entry.key);
    } else if (int.tryParse(text) case final value?) {
      result[entry.key] = _monsterBookCoreStatKeys.contains(entry.key)
          ? max(0, value)
          : value;
    }
  }
  return result;
}

extension _OculumHomeSecondaryPages on _OculumHomePageState {
  // RIPOSO
  // =====================================================

  int artIntegrityMaximum() {
    return oculumArtMaximumValue(
          level: leggiNumero(livelloController),
          grade: leggiNumero(gradoController),
        ) +
        ascensionDustIntegritaMassimaBonus;
  }

  int artIntegrityEffectiveMaximum(CharacterArt art) {
    return artIntegrityMaximum() + max(0, art.bonusIntegritaNucleoTemporaneo);
  }

  void ensureArtIntegrityValue(int artIndex) {
    if (artIndex < 0 || artIndex >= arti.length) return;
    final art = arti[artIndex];
    if (!art.hasIntegrity) return;
    final maximum = artIntegrityEffectiveMaximum(art);
    if (art.integritaCorrente < 0) {
      art.integritaCorrente = maximum;
    } else if (art.integritaCorrente > maximum) {
      art.integritaCorrente = maximum;
    }
  }

  void ensureArtIntegrityValues() {
    for (var i = 0; i < arti.length; i++) {
      ensureArtIntegrityValue(i);
    }
  }

  void _patchCurrentSheetArtIntegrity(Iterable<int> artIndexes) {
    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      return;
    }
    final raw = schedePersonaggio[schedaCorrente]['arti'];
    if (raw is! List) return;
    for (final i in artIndexes) {
      if (i < 0 || i >= arti.length || i >= raw.length) continue;
      final item = raw[i];
      if (item is Map) {
        item['integritaCorrente'] = arti[i].integritaCorrente;
        item['esaurimentoCompleto'] = arti[i].esaurimentoCompleto;
        item['bonusIntegritaNucleoTemporaneo'] =
            arti[i].bonusIntegritaNucleoTemporaneo;
      }
    }
  }

  void scheduleArtIntegritySave(
    Iterable<int> artIndexes, {
    bool immediate = false,
  }) {
    final validIndexes = artIndexes
        .where((index) => index >= 0 && index < arti.length)
        .toSet();
    if (validIndexes.isEmpty) return;
    _patchCurrentSheetArtIntegrity(validIndexes);
    recordArtIntegrityProgress(validIndexes, immediate: immediate);
  }

  void _patchCurrentSheetArtSkillLevel(int artIndex, int skillIndex) {
    if (schedaCorrente < 0 || schedaCorrente >= schedePersonaggio.length) {
      return;
    }
    if (artIndex < 0 || artIndex >= arti.length) return;
    if (skillIndex < 0 || skillIndex >= arti[artIndex].skills.length) return;
    final sheet = schedePersonaggio[schedaCorrente];
    final sheetArts = sheet['arti'];
    if (sheetArts is! List || artIndex >= sheetArts.length) return;
    final art = sheetArts[artIndex];
    if (art is! Map || art['skills'] is! List) return;
    final skills = art['skills'] as List;
    if (skillIndex >= skills.length) return;
    final skill = skills[skillIndex];
    if (skill is Map) {
      skill['livello'] = arti[artIndex].skills[skillIndex].livello;
      skill['activeTurnsRemaining'] =
          arti[artIndex].skills[skillIndex].activeTurnsRemaining;
    }
  }

  void scheduleArtSkillLevelSave(
    int artIndex,
    int skillIndex, {
    bool immediate = false,
  }) {
    _patchCurrentSheetArtSkillLevel(artIndex, skillIndex);
    recordArtSkillLevelProgress(artIndex, skillIndex, immediate: immediate);
  }

  void setArtIntegrityValue(
    int artIndex,
    int value, {
    bool immediateSave = false,
  }) {
    if (artIndex < 0 || artIndex >= arti.length) return;
    final art = arti[artIndex];
    if (!art.hasIntegrity) return;
    final maximum = artIntegrityEffectiveMaximum(art);
    final next = value.clamp(0, maximum).toInt();
    final previous = art.integritaCorrente;
    if (previous == next) return;
    art.integritaCorrente = next;
    final spent = max(0, previous - next);
    registraIntegritaPersaPotenzaNucleo(spent);
    final temporaryBefore = art.bonusIntegritaNucleoTemporaneo;
    if (spent > 0 && temporaryBefore > 0) {
      art.bonusIntegritaNucleoTemporaneo = max(0, temporaryBefore - spent);
      aggiornaBonusDanniPotenzaNucleo(
        previousIntegrity: previous,
        nextIntegrity: next,
        temporaryBefore: temporaryBefore,
        temporaryAfter: art.bonusIntegritaNucleoTemporaneo,
      );
    } else if (previous > 0 && next == 0) {
      aggiornaBonusDanniPotenzaNucleo(
        previousIntegrity: previous,
        nextIntegrity: next,
        temporaryBefore: temporaryBefore,
        temporaryAfter: temporaryBefore,
      );
    }
    if (previous > 0 && next == 0) {
      art.esaurimentoCompleto = true;
      checkArtIntegrityBreakAsh(previous, next, art.nome);
    }
    notifyArtIntegrityChanged(artIndex);
    scheduleArtIntegritySave(<int>[artIndex], immediate: immediateSave);
  }

  void checkArtIntegrityBreakAsh(int previous, int next, String artName) {
    if (previous <= 0 || next != 0) return;
    final roll = Random.secure().nextInt(100) + 1;
    final success = roll <= oculumArtIntegrityBreakAshChancePercent;
    final fainting = success ? modificaCenereControllata(1) : null;
    final label = artName.trim().isEmpty ? t('Art', 'Art') : artName.trim();
    final message = t(
      'Rottura Integrita Art ($label): $roll su 100, '
          'Cenere ${success ? "+1" : "non ottenuta"} '
          '(probabilita $oculumArtIntegrityBreakAshChancePercent%).',
      'Art Integrity break ($label): $roll out of 100, '
          'Ash ${success ? "+1" : "not gained"} '
          '($oculumArtIntegrityBreakAshChancePercent% chance).',
    );
    aggiungiLog(fainting == null ? message : '$message\n$fainting');
  }

  int artUseCost(int baseCost) {
    return oculumArtUseCostForDifficulty(
      baseCost,
      normalizedCampaignDifficulty(),
    );
  }

  int consumeArtIntegrityAndResolveDebuff(
    int artIndex,
    int cost, {
    int skillLevel = 1,
  }) {
    if (artIndex < 0 || artIndex >= arti.length || cost <= 0) return 0;
    if (!arti[artIndex].hasIntegrity) return 0;
    ultimoDannoNucleoEvitato = false;
    HiddenEyeStat? luckStat;
    for (final stat in hiddenEyeStats) {
      if (stat.id == 'fortuna' && stat.unlocked) {
        luckStat = stat;
        break;
      }
    }
    final luck = luckStat == null ? 0 : hiddenEyeTotal(luckStat);
    final protectionChance = oculumCoreProtectionChancePercent(
      luck: luck,
      skillLevel: skillLevel,
    );
    if (protectionChance > 0 &&
        oculumPercentRollSucceeds(
          chancePercent: protectionChance,
          rollBasisPoints: Random.secure().nextInt(10000),
        )) {
      ultimoDannoNucleoEvitato = true;
      return 0;
    }
    final art = arti[artIndex];
    ensureArtIntegrityValue(artIndex);
    final previous = art.integritaCorrente;
    final next = oculumArtValueAfterActivation(previous, cost: cost);
    if (next == previous) return 0;
    art.integritaCorrente = next;
    final temporaryBefore = art.bonusIntegritaNucleoTemporaneo;
    registraIntegritaPersaPotenzaNucleo(max(0, previous - next));
    art.bonusIntegritaNucleoTemporaneo = max(0, temporaryBefore - cost);
    aggiornaBonusDanniPotenzaNucleo(
      previousIntegrity: previous,
      nextIntegrity: next,
      temporaryBefore: temporaryBefore,
      temporaryAfter: art.bonusIntegritaNucleoTemporaneo,
    );
    if (previous > 0 && next == 0) {
      art.esaurimentoCompleto = true;
      checkArtIntegrityBreakAsh(previous, next, art.nome);
    }

    grantTrueSoulBurnSpendBenefits(
      spent: max(0, previous - next),
      source: t('Art', 'Art'),
    );

    // L'integrità viene consumata, ma non modifica più casualmente e in modo
    // permanente la DT generale della scheda.
    return 0;
  }

  void aggiornaBonusDanniPotenzaNucleo({
    required int previousIntegrity,
    required int nextIntegrity,
    required int temporaryBefore,
    required int temporaryAfter,
  }) {
    var nextBonus = nucleoPotenzaBonusDanniPercentuale;
    if (temporaryBefore > 0 && temporaryAfter == 0) {
      nextBonus = max(nextBonus, 50);
    }
    if (previousIntegrity > 0 && nextIntegrity == 0 && temporaryAfter == 0) {
      nextBonus = max(nextBonus, 100);
    }
    if (nextBonus == nucleoPotenzaBonusDanniPercentuale) return;
    nucleoPotenzaBonusDanniPercentuale = nextBonus;
    final text = nextBonus >= 100
        ? t(
            'Potenza del nucleo: il Nucleo è distrutto. I danni sono +100% fino al prossimo riposo lungo.',
            'Core Power: the Core is destroyed. Damage is +100% until the next long rest.',
          )
        : t(
            'Potenza del nucleo: la riserva di +50 integrità è esaurita. I danni sono +50% fino al prossimo riposo lungo.',
            'Core Power: the +50 integrity reserve is exhausted. Damage is +50% until the next long rest.',
          );
    risultato = text;
    ultimoEventoRiposo = text;
    aggiungiLog(text);
  }

  void recuperaIntegritaArtTotale(int artIndex) {
    if (artIndex < 0 || artIndex >= arti.length) return;
    ensureArtIntegrityValue(artIndex);
    final maximum = artIntegrityMaximum();
    if (arti[artIndex].integritaCorrente >= maximum) return;
    setArtIntegrityValue(artIndex, maximum, immediateSave: true);
    risultato = t(
      'Integrità di ${arti[artIndex].nome} recuperata completamente.',
      '${arti[artIndex].nome} integrity fully recovered.',
    );
    aggiungiLog(risultato);
    notifyDiceResultChanged();
  }

  int medicinaAttualeAggiustaNucleo() {
    for (final stat in hiddenEyeStats) {
      if (stat.id == 'medicina') return hiddenEyeTotal(stat);
    }
    return hiddenEyeDerivedBonus('medicina');
  }

  String nomeArtPerAggiustaNucleo(int artIndex) {
    final name = arti[artIndex].nome.trim();
    return name.isEmpty ? '${t('Art', 'Art')} ${artIndex + 1}' : name;
  }

  String bonusConSegno(int value) => value >= 0 ? '+$value' : '$value';

  Future<void> mostraDialogAggiustaNucleo(int artIndex) async {
    if (artIndex < 0 || artIndex >= arti.length) return;
    if (!aggiustaNucleoDisponibile()) return;

    ensureArtIntegrityValue(artIndex);
    final maximum = artIntegrityMaximum();
    final current = arti[artIndex].integritaCorrente.clamp(0, maximum).toInt();
    final senkaRepair =
        senkaMaskItem != null && arti[artIndex].nome == "L'Ombra Mascherata";
    if (current >= maximum && !senkaRepair) return;

    final targetArt = arti[artIndex];
    final targetSheetTag = sheetTagAt(schedaCorrente);
    final artName = nomeArtPerAggiustaNucleo(artIndex);
    final medicine = senkaRepair
        ? hiddenEyeStats
                  .where((s) => s.id == 'velo')
                  .map(hiddenEyeTotal)
                  .firstOrNull ??
              hiddenEyeDerivedBonus('velo')
        : medicinaAttualeAggiustaNucleo();
    final maximumIntegrityBonus = oculumRepairCoreMaximumIntegrityBonus(
      maximum,
    );

    aggiustaNucleoInCorso = true;
    notifyAggiustaNucleoDisponibilitaChanged();

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        const dialogBackground = Color(0xFF10121A);
        final accent = readableOnTheme(
          tertiaryColor,
          background: dialogBackground,
          minRatio: 4.5,
        );
        return AlertDialog(
          backgroundColor: dialogBackground,
          title: Text(
            t('Aggiusta nucleo', 'Repair core'),
            style: TextStyle(color: accent, fontWeight: FontWeight.w900),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                cleanUiText(artName),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              smallInfoText(
                '${t('Integrità Art', 'Art Integrity')}: $current / $maximum',
                color: Colors.white,
              ),
              const SizedBox(height: 6),
              smallInfoText(
                '${senkaRepair ? t('Bonus Velo applicato', 'Applied Veil bonus') : t('Bonus Medicina applicato', 'Applied Medicine bonus')}: ${bonusConSegno(medicine)}',
                color: accent,
              ),
              if (maximumIntegrityBonus > 0) ...[
                const SizedBox(height: 6),
                smallInfoText(
                  t(
                    'Integrità massima oltre 100: +$maximumIntegrityBonus recupero.',
                    'Maximum Integrity above 100: +$maximumIntegrityBonus recovery.',
                  ),
                  color: eyePupilGlowColor,
                ),
              ],
              const SizedBox(height: 12),
              smallInfoText(
                t(
                  senkaRepair
                      ? 'Tiri 1d10 + Velo. Lo Scudo Oculum sotto il massimo recupera il totale effettivo, anche oltre 20; se spezzato, tre quarti per eccesso. L’integrità Art segue il suo arrotondamento ordinario.'
                      : 'Confermando tiri una sola volta 1d10 + Medicina. Il totale viene arrotondato alla decina: unità 0–5 in basso, 6–9 in alto.',
                  senkaRepair
                      ? 'Roll 1d10 + Veil. The mask shield recovers the actual total, or three quarters rounded up if broken; Art integrity keeps its usual rounding.'
                      : 'Confirming rolls 1d10 + Medicine once. The total is rounded to tens: units 0–5 down, 6–9 up.',
                ),
                color: Colors.grey.shade300,
              ),
              const SizedBox(height: 10),
              smallInfoText(
                t(
                  'Puoi usare Aggiusta nucleo su una sola Art fino al prossimo riposo lungo.',
                  'You can use Repair core on only one Art until the next long rest.',
                ),
                color: Colors.orange.shade200,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(t('Annulla', 'Cancel')),
            ),
            ElevatedButton.icon(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              icon: const Icon(Icons.build_circle_outlined),
              label: Text(t('Conferma', 'Confirm')),
            ),
          ],
        );
      },
    );

    if (!mounted) return;
    if (confirmed != true) {
      aggiustaNucleoInCorso = false;
      notifyAggiustaNucleoDisponibilitaChanged();
      return;
    }

    final targetStillValid =
        artIndex < arti.length &&
        identical(arti[artIndex], targetArt) &&
        sheetTagAt(schedaCorrente) == targetSheetTag;
    if (!targetStillValid || aggiustaNucleoUsato) {
      aggiustaNucleoInCorso = false;
      notifyAggiustaNucleoDisponibilitaChanged();
      return;
    }

    final d10 = Random().nextInt(10) + 1;
    final rawTotal = d10 + medicine;
    final roundedTotal = oculumAggiustaNucleoRoundedTotal(rawTotal);
    final boostedTotal = roundedTotal + maximumIntegrityBonus;
    if (senkaRepair) repairSenkaMaskShield(rawTotal);
    final before = targetArt.integritaCorrente.clamp(0, maximum).toInt();
    final effectiveRecovery = oculumAggiustaNucleoEffectiveRecovery(
      current: before,
      maximum: maximum,
      roundedTotal: boostedTotal,
    );
    final lostRecovery = max(0, boostedTotal - effectiveRecovery);

    final after = before + effectiveRecovery;
    targetArt.integritaCorrente = after;
    aggiustaNucleoUsato = true;
    aggiustaNucleoInCorso = false;

    final lossText = lostRecovery > 0
        ? t(
            '\nRecupero non applicato per il massimale: $lostRecovery.',
            '\nRecovery not applied because of the maximum: $lostRecovery.',
          )
        : '';
    risultato = t(
      'Aggiusta nucleo — $artName\n'
          'd10: $d10\n'
          'Medicina: ${bonusConSegno(medicine)}\n'
          'Totale prima dell’arrotondamento: $rawTotal\n'
          'Totale arrotondato: $roundedTotal\n'
          'Bonus massimale Integrità oltre 100: +$maximumIntegrityBonus → $boostedTotal\n'
          'Integrità Art effettivamente recuperata: $effectiveRecovery$lossText',
      'Repair core — $artName\n'
          'd10: $d10\n'
          'Medicine: ${bonusConSegno(medicine)}\n'
          'Total before rounding: $rawTotal\n'
          'Rounded total: $roundedTotal\n'
          'Maximum Integrity bonus above 100: +$maximumIntegrityBonus → $boostedTotal\n'
          'Art Integrity actually recovered: $effectiveRecovery$lossText',
    );
    final completedResult = OculumAggiustaNucleoResult(
      message: risultato,
      artName: artName,
      d10: d10,
      medicine: medicine,
      rawTotal: rawTotal,
      roundedTotal: roundedTotal,
      effectiveRecovery: effectiveRecovery,
      lostRecovery: lostRecovery,
      integrityBefore: before,
      integrityAfter: after,
      integrityMaximum: maximum,
    );
    ultimoRisultatoAggiustaNucleo = completedResult;
    dadoMostrato = '$d10';
    dadoMostratoFacce = 10;
    tiroCriticoUno = false;
    tiroCriticoVenti = false;
    aggiungiLog(risultato);

    notifyArtIntegrityChanged(artIndex);
    notifyAggiustaNucleoDisponibilitaChanged();
    notifyDiceResultChanged();

    scheduleArtIntegritySave(<int>[artIndex], immediate: true);
    recordAggiustaNucleoProgress(immediate: true);
    programmaSalvataggio(
      invalidateCaches: false,
      delay: const Duration(milliseconds: 420),
    );

    if (mounted) {
      await mostraRisultatoAggiustaNucleo(completedResult);
    }
  }

  Future<void> mostraRisultatoAggiustaNucleo(
    OculumAggiustaNucleoResult result,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF090B12),
        contentPadding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: aggiustaNucleoResultPanel(result),
        ),
        actions: [
          ElevatedButton.icon(
            onPressed: () => Navigator.of(dialogContext).pop(),
            icon: const Icon(Icons.check_circle_outline),
            label: Text(t('Chiudi', 'Close')),
          ),
        ],
      ),
    );
  }

  Widget artIntegrityAggiustaNucleoControl(int artIndex) {
    return ValueListenableBuilder<int>(
      valueListenable: artIntegrityListenable(artIndex),
      builder: (context, value, child) {
        final maximum = max(1, artIntegrityEffectiveMaximum(arti[artIndex]));
        return ValueListenableBuilder<int>(
          valueListenable: aggiustaNucleoDisponibileRevision,
          builder: (context, revision, child) {
            final available = aggiustaNucleoDisponibile();
            final full = value >= maximum;
            final enabled = available && !full;
            final brokenCoreProfile = oculumBrokenCoreDamageProfile(
              normalizedCampaignDifficulty(),
            );
            final buttonLabel = aggiustaNucleoUsato
                ? t('Già usato fino al riposo lungo', 'Used until long rest')
                : aggiustaNucleoInCorso
                ? t('Aggiusta nucleo in corso…', 'Repairing core…')
                : full
                ? t('Integrità al massimo', 'Integrity at maximum')
                : t('Aggiusta nucleo', 'Repair core');
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: artIntegrityBar(artIndex, maxWidth: 1000)),
                    const SizedBox(width: 8),
                    Text(
                      '${value.clamp(0, maximum).toInt()} / $maximum',
                      style: TextStyle(
                        color: artIntegrityColorForValue(value, maximum),
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                if (value <= 0) ...[
                  const SizedBox(height: 7),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red.shade900.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: Colors.redAccent.withValues(alpha: 0.65),
                      ),
                    ),
                    child: Text(
                      t(
                        'NUCLEO ROTTO · Quando il danno raggiunge la Vita: ${brokenCoreProfile.chancePercent.toStringAsFixed(0)}% di perdere 1/${brokenCoreProfile.currentHpDivisor} della Vita attuale.',
                        'BROKEN CORE · When damage reaches Life: ${brokenCoreProfile.chancePercent.toStringAsFixed(0)}% chance to lose 1/${brokenCoreProfile.currentHpDivisor} of current Life.',
                      ),
                      style: const TextStyle(
                        color: Colors.redAccent,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 7),
                OutlinedButton.icon(
                  onPressed: enabled
                      ? () => mostraDialogAggiustaNucleo(artIndex)
                      : null,
                  icon: Icon(
                    aggiustaNucleoUsato
                        ? Icons.lock_outline
                        : Icons.build_circle_outlined,
                    size: 17,
                  ),
                  label: Text(
                    buttonLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: artAccentColor(artIndex),
                    side: BorderSide(
                      color: enabled
                          ? artAccentColor(artIndex)
                          : Colors.grey.shade700,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  double artIntegrityFraction(int artIndex) {
    ensureArtIntegrityValue(artIndex);
    final maximum = artIntegrityMaximum();
    if (maximum <= 0) return 0;
    return (arti[artIndex].integritaCorrente / maximum).clamp(0.0, 1.0);
  }

  double _artColorDistance(Color a, Color b) {
    final dr = a.r - b.r;
    final dg = a.g - b.g;
    final db = a.b - b.b;
    return dr * dr + dg * dg + db * db;
  }

  Color artIntegrityStartColor() {
    final signature = Object.hash(
      primaryColor.toARGB32(),
      eyePupilGlowColor.toARGB32(),
    );
    if (signature == artIntegrityColorThemeSignature &&
        cachedArtIntegrityStartColor != null) {
      return cachedArtIntegrityStartColor!;
    }
    const targetRed = Color(0xFFE53935);
    final color =
        _artColorDistance(primaryColor, targetRed) >=
            _artColorDistance(eyePupilGlowColor, targetRed)
        ? primaryColor
        : eyePupilGlowColor;
    artIntegrityColorThemeSignature = signature;
    cachedArtIntegrityStartColor = color;
    cachedArtIntegrityColors.clear();
    return color;
  }

  Color artIntegrityColorForValue(int current, int maximum) {
    final startColor = artIntegrityStartColor();
    final safeMaximum = max(1, maximum);
    final safeCurrent = current.clamp(0, safeMaximum).toInt();
    final cacheKey = '$safeMaximum:$safeCurrent';
    final cached = cachedArtIntegrityColors[cacheKey];
    if (cached != null) return cached;
    final value = (safeCurrent / safeMaximum).clamp(0.0, 1.0);
    late final Color color;
    if (value <= 0.01) {
      color = const Color(0xFF252329);
      cachedArtIntegrityColors[cacheKey] = color;
      return color;
    }
    final consumed = 1 - value;
    if (consumed <= 0.45) {
      color = Color.lerp(startColor, const Color(0xFFE53935), consumed / 0.45)!;
    } else if (consumed <= 0.78) {
      color = Color.lerp(
        const Color(0xFFE53935),
        const Color(0xFF9E1B1B),
        (consumed - 0.45) / 0.33,
      )!;
    } else {
      color = Color.lerp(
        const Color(0xFF9E1B1B),
        const Color(0xFF5A1021),
        ((consumed - 0.78) / 0.21).clamp(0.0, 1.0),
      )!;
    }
    cachedArtIntegrityColors[cacheKey] = color;
    return color;
  }

  Widget artIntegrityBar(
    int artIndex, {
    double height = 4,
    double maxWidth = 260,
  }) {
    ensureArtIntegrityValue(artIndex);
    return ValueListenableBuilder<int>(
      valueListenable: artIntegrityListenable(artIndex),
      builder: (context, value, child) {
        oculumProgressProfileCount('artBarRebuilds');
        final maximum = max(1, artIntegrityEffectiveMaximum(arti[artIndex]));
        final fraction = (value / maximum).clamp(0.0, 1.0);
        return Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: RepaintBoundary(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: SizedBox(
                  height: height,
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.58),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: fraction,
                        heightFactor: 1,
                        child: ColoredBox(
                          color: artIntegrityColorForValue(value, maximum),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget artDamageRestPanel() {
    final unlockedIndexes = <int>[
      for (var i = 0; i < arti.length; i++)
        if (arti[i].sbloccata) i,
    ];
    if (unlockedIndexes.isEmpty) return const SizedBox.shrink();
    if (!unlockedIndexes.contains(artIntegrityRestIndex)) {
      artIntegrityRestIndex = unlockedIndexes.first;
    }
    final selectedIndex = artIntegrityRestIndex;
    ensureArtIntegrityValue(selectedIndex);

    return gothicPanel(
      borderColor: artIntegrityStartColor(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButtonFormField<int>(
            initialValue: selectedIndex,
            dropdownColor: const Color(0xFF10121A),
            decoration: fieldDecoration(t('Art interessata', 'Selected Art')),
            items: [
              for (final index in unlockedIndexes)
                DropdownMenuItem<int>(
                  value: index,
                  child: Text(
                    cleanUiText(
                      arti[index].nome.trim().isEmpty
                          ? '${t('Art', 'Art')} ${index + 1}'
                          : arti[index].nome,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) {
              if (value == null || value == artIntegrityRestIndex) return;
              setState(() => artIntegrityRestIndex = value);
            },
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder<int>(
            valueListenable: artIntegrityListenable(selectedIndex),
            builder: (context, value, child) {
              final maximum = artIntegrityEffectiveMaximum(arti[selectedIndex]);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  restEditableTile(
                    label: arti[selectedIndex].nome,
                    value: value.clamp(0, maximum).toInt(),
                    color: artIntegrityColorForValue(value, maximum),
                    icon: Icons.auto_awesome,
                    allowNegative: false,
                    onMinus: () =>
                        setArtIntegrityValue(selectedIndex, value - 1),
                    onPlus: () =>
                        setArtIntegrityValue(selectedIndex, value + 1),
                    onTap: () => mostraDialogValoreRiposo(
                      label: arti[selectedIndex].nome,
                      value: value,
                      onChanged: (next) => setArtIntegrityValue(
                        selectedIndex,
                        next,
                        immediateSave: true,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: value < maximum
                        ? () => recuperaIntegritaArtTotale(selectedIndex)
                        : null,
                    icon: const Icon(Icons.restore),
                    label: Text(t('Recupero totale Art', 'Fully recover Art')),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> mostraDialogValoreRiposo({
    required String label,
    required int value,
    required void Function(int) onChanged,
  }) async {
    final controller = TextEditingController(text: value.toString());
    final result = await showDialog<int>(
      context: context,
      builder: (context) {
        const dialogBackground = Color(0xFF10121A);
        final dialogAccent = readableOnTheme(
          tertiaryColor,
          background: dialogBackground,
          minRatio: 4.5,
        );
        return AlertDialog(
          backgroundColor: dialogBackground,
          title: Text(
            cleanUiText(label),
            style: TextStyle(color: dialogAccent, fontWeight: FontWeight.bold),
          ),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            autofocus: true,
            style: const TextStyle(color: Colors.white),
            decoration: fieldDecoration(t('Valore', 'Value')),
            onSubmitted: (value) {
              Navigator.pop(context, int.tryParse(value.trim()) ?? 0);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t('Annulla', 'Cancel')),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(
                  context,
                  int.tryParse(controller.text.trim()) ?? 0,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: dialogAccent,
                foregroundColor: readableOnTheme(
                  Colors.white,
                  background: dialogAccent,
                ),
              ),
              child: Text(t('Applica', 'Apply')),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (result == null) return;
    onChanged(result);
  }

  Widget restEditableTile({
    required String label,
    required int value,
    required Color color,
    required VoidCallback onMinus,
    required VoidCallback onPlus,
    required VoidCallback onTap,
    IconData icon = Icons.tune,
    bool allowNegative = true,
  }) {
    const tileFill = Color(0xFF080A12);
    final accentColor = readableOnTheme(
      color,
      background: tileFill,
      minRatio: 3.2,
    );
    final positive = value > 0;
    final negative = value < 0;
    final valueColor = negative
        ? Colors.redAccent
        : positive
        ? Colors.greenAccent
        : Colors.white;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: tileFill,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: accentColor.withValues(alpha: 0.72)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 16, color: accentColor),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      cleanUiText(label),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: accentColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  '${positive ? '+' : ''}$value',
                  maxLines: 1,
                  style: TextStyle(
                    color: valueColor,
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    height: 1,
                  ),
                ),
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  Expanded(
                    child: IconButton.filledTonal(
                      tooltip: '-1',
                      onPressed: !allowNegative && value <= 0 ? null : onMinus,
                      icon: const Icon(Icons.remove),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: IconButton.filledTonal(
                      tooltip: '+1',
                      onPressed: onPlus,
                      icon: const Icon(Icons.add),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget restEditableGrid(List<Widget> children) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 700
            ? 4
            : constraints.maxWidth >= 420
            ? 2
            : 1;
        const spacing = 8.0;
        final itemWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children)
              SizedBox(width: itemWidth, child: child),
          ],
        );
      },
    );
  }

  Widget restCalendarPanel() {
    final currentDay = oculumCurrentDay();
    final currentPhase = oculumPhaseForDay(currentDay);
    final phaseDay = oculumDayInPhase(currentDay);
    final phases = oculumCalendarPhases();
    // Migrated campaign time belongs to its Master. Preserve manual editing
    // only for legacy calendars that have no campaign origin yet.
    final canEditCalendar =
        worldClockProgress.calendarOriginDay <= 0 || worldClockAuthority;

    return gothicPanel(
      borderColor: primaryColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.calendar_month, color: primaryColor, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t('Giorni e Ciclo Oculum', 'Oculum Days and Cycle'),
                  style: TextStyle(
                    color: primaryColor,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          smallInfoText(
            t(
              'Giorno = 9 ore. Tremana = 3 giorni, Semana = 6 giorni, Dodemana = 12 giorni. Nuova Fase = stagione mutabile. Ciclo Pieno = 369 giorni.',
              'Day = 9 hours. Tremana = 3 days, Semana = 6 days, Dodemana = 12 days. New Phase = mutable season. Full Cycle = 369 days.',
            ),
          ),
          if (!canEditCalendar)
            smallInfoText(
              t(
                'Il tempo della campagna è gestito dal Master.',
                'Campaign time is controlled by its Master.',
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 220,
                child: DropdownButtonFormField<String>(
                  key: ValueKey(
                    'calendar_phase_${currentSheetScrollId()}_${currentPhase.id}_$canEditCalendar',
                  ),
                  isExpanded: true,
                  initialValue: currentPhase.id,
                  dropdownColor: const Color(0xFF10121A),
                  decoration: fieldDecoration(t('Nuova Fase', 'New Phase')),
                  items: [
                    for (final phase in phases)
                      DropdownMenuItem(
                        value: phase.id,
                        child: Text(
                          cleanUiText(t(phase.nameIt, phase.nameEn)),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: !canEditCalendar
                      ? null
                      : (value) {
                          if (value == null) return;
                          final phase = phases.firstWhere(
                            (item) => item.id == value,
                            orElse: () => phases.first,
                          );
                          impostaGiornoOculum(phase.startDay);
                        },
                ),
              ),
              SizedBox(
                width: 150,
                child: DropdownButtonFormField<int>(
                  key: ValueKey(
                    'calendar_day_${currentSheetScrollId()}_${currentDay}_$canEditCalendar',
                  ),
                  isExpanded: true,
                  initialValue: phaseDay
                      .clamp(1, currentPhase.duration)
                      .toInt(),
                  dropdownColor: const Color(0xFF10121A),
                  decoration: fieldDecoration(t('Giorno fase', 'Phase day')),
                  items: [
                    for (var i = 1; i <= currentPhase.duration; i++)
                      DropdownMenuItem(
                        value: i,
                        child: Text('$i/${currentPhase.duration}'),
                      ),
                  ],
                  onChanged: !canEditCalendar
                      ? null
                      : (value) {
                          if (value == null) return;
                          impostaGiornoOculum(
                            currentPhase.startDay + value - 1,
                          );
                        },
                ),
              ),
              SizedBox(
                width: 150,
                child: canEditCalendar
                    ? campoTesto(
                        label: t('Giorno ciclo', 'Cycle day'),
                        controller: oculumCurrentDayController,
                        helper: '1-369',
                      )
                    : TextField(
                        controller: oculumCurrentDayController,
                        readOnly: true,
                        enabled: false,
                        decoration: fieldDecoration(
                          t('Giorno ciclo', 'Cycle day'),
                        ),
                      ),
              ),
              IconButton.filledTonal(
                tooltip: t('Applica giorno', 'Apply day'),
                onPressed: !canEditCalendar
                    ? null
                    : () => impostaGiornoOculum(
                        leggiNumero(oculumCurrentDayController),
                      ),
                icon: const Icon(Icons.check),
              ),
              IconButton.filledTonal(
                tooltip: t('Giorno precedente', 'Previous day'),
                onPressed: !canEditCalendar
                    ? null
                    : () => avanzaGiorniOculum(-1),
                icon: const Icon(Icons.remove),
              ),
              IconButton.filledTonal(
                tooltip: t('Giorno successivo', 'Next day'),
                onPressed: !canEditCalendar
                    ? null
                    : () => avanzaGiorniOculum(1),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF080A12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: primaryColor.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cleanUiText(oculumCurrentPhaseLabel()),
                  style: TextStyle(
                    color: tertiaryColor,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                smallInfoText(
                  t(currentPhase.descriptionIt, currentPhase.descriptionEn),
                ),
                const SizedBox(height: 8),
                smallInfoText(
                  t(
                    'Tremana ${oculumTremanaDay(currentDay)}/3 - Semana ${oculumSemanaDay(currentDay)}/6 - Dodemana ${oculumDodemanaDay(currentDay)}/12.',
                    'Tremana ${oculumTremanaDay(currentDay)}/3 - Semana ${oculumSemanaDay(currentDay)}/6 - Dodemana ${oculumDodemanaDay(currentDay)}/12.',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget restForceStatePanel() {
    final active = statoForzaAttivo.trim().isNotEmpty;
    final threshold = sogliaStatoForzaHp();
    final hp = hpCorrenti();

    return gothicPanel(
      borderColor: active ? Colors.orangeAccent : const Color(0xffbda889),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                active ? Icons.local_fire_department : Icons.bolt,
                color: active ? Colors.orangeAccent : const Color(0xffbda889),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t('Stato di Forza', 'Force State'),
                  style: TextStyle(
                    color: active
                        ? Colors.orangeAccent
                        : const Color(0xffbda889),
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            cleanUiText(statoForzaNomeAttivo()),
            style: TextStyle(
              color: active ? Colors.orangeAccent : Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          smallInfoText(statoForzaDescrizioneAttiva()),
          const SizedBox(height: 8),
          smallInfoText(
            t(
              'Soglia: $hp/$threshold HP. Si attiva quando scendi a un quarto della vita massima o meno.',
              'Threshold: $hp/$threshold HP. It activates when you drop to one quarter of maximum life or lower.',
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: hp <= threshold ? controllaStatoForzaDopoHp : null,
                icon: const Icon(Icons.casino),
                label: Text(t('Controlla soglia', 'Check threshold')),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  setState(() {
                    final finale = terminaStatoForzaAttivo(
                      applicaEsitoEsplosione: false,
                    );
                    risultato = finale.isEmpty
                        ? t('Stato di forza resettato.', 'Force state reset.')
                        : finale;
                    ultimoEventoRiposo = risultato;
                    aggiungiLog(risultato);
                  });
                  programmaSalvataggio();
                },
                icon: const Icon(Icons.refresh),
                label: Text(t('Reset', 'Reset')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget restSurvivalOverviewPanel() {
    final cenere = max(0, leggiNumero(cenereController));
    final faces = cenere >= 3 ? dadoSvenimentoCenere(cenere) : 120;
    final difficulty = difficoltaSvenimentoCenere(cenere);
    final bonus = bonusSvenimentoCenere();

    Widget chip({
      required IconData icon,
      required String label,
      required String value,
      required Color color,
    }) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.66)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(width: 7),
            Text(
              cleanUiText(label),
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w900,
                fontSize: 12,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              cleanUiText(value),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    }

    return gothicPanel(
      borderColor: personaggioSvenuto ? Colors.redAccent : eyePupilGlowColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                personaggioSvenuto ? Icons.visibility_off : Icons.monitor_heart,
                color: personaggioSvenuto
                    ? Colors.redAccent
                    : eyePupilGlowColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t('Sopravvivenza rapida', 'Quick survival'),
                  style: TextStyle(
                    color: personaggioSvenuto
                        ? Colors.redAccent
                        : eyePupilGlowColor,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (personaggioSvenuto)
                OutlinedButton.icon(
                  onPressed: svegliaDaSvenimento,
                  icon: const Icon(Icons.visibility),
                  label: Text(t('Sveglia', 'Wake up')),
                ),
              if (schedaAttivaCaduta)
                OutlinedButton.icon(
                  onPressed: effettuaTiroMorteSchedaAttiva,
                  icon: const Icon(Icons.favorite_outline),
                  label: Text(t('Tiro morte', 'Death save')),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              chip(
                icon: Icons.local_fire_department,
                label: 'Cenere',
                value: '$cenere',
                color: Colors.orangeAccent,
              ),
              chip(
                icon: Icons.casino,
                label: t('Controllo', 'Check'),
                value: cenere >= 3 ? '1d$faces+$bonus > $difficulty' : '-',
                color: tertiaryColor,
              ),
              chip(
                icon: personaggioSvenuto
                    ? Icons.visibility_off
                    : Icons.visibility,
                label: t('Stato', 'State'),
                value: personaggioSvenuto
                    ? t('Incosciente', 'Unconscious')
                    : t('Cosciente', 'Conscious'),
                color: personaggioSvenuto ? Colors.redAccent : Colors.green,
              ),
              chip(
                icon: Icons.calendar_today,
                label: t('Giorno', 'Day'),
                value: '${oculumCurrentDay()}',
                color: primaryColor,
              ),
            ],
          ),
          const SizedBox(height: 10),
          smallInfoText(
            t(
              'Fuori dal combattimento ogni aumento da 3 Cenere controlla lo svenimento. In combattimento il controllo avviene solo a 6, 9, 12… Cenere: se fallisce dà Vista appannata (-1 ai tiri per un turno); lo svenimento ha solo l’1% di probabilità da 12 Cenere. Il tiro resta nei log.',
              'Outside combat, each increase from 3 Ash checks for fainting. In combat checks happen only at 6, 9, 12… Ash: failure gives Blurred vision (-1 to rolls for one turn); fainting has only a 1% chance from 12 Ash. Rolls remain in the log.',
            ),
          ),
          if (cenere >= 3 && cenere > cenereSvenimentoUltimoControllo) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  final svenimento = controllaCenereModificataManualmente();
                  if (svenimento == null || svenimento.trim().isEmpty) {
                    risultato = t(
                      'La Cenere è già stata controllata fino al valore attuale.',
                      'Ash has already been checked up to the current value.',
                    );
                  } else {
                    risultato = svenimento;
                  }
                  ultimoEventoRiposo = risultato;
                  aggiungiLog(risultato);
                });
                programmaSalvataggio();
              },
              icon: const Icon(Icons.casino),
              label: Text(t('Controlla Cenere', 'Check Ash')),
            ),
          ],
        ],
      ),
    );
  }

  Widget restStressStatePanel() {
    return gothicPanel(
      borderColor: sottoStress ? Colors.orangeAccent : tertiaryColor,
      child: SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: sottoStress,
        activeThumbColor: Colors.orangeAccent,
        secondary: Icon(
          Icons.psychology_alt,
          color: sottoStress ? Colors.orangeAccent : tertiaryColor,
        ),
        title: Text(t('Sotto stress', 'Under stress')),
        subtitle: Text(
          t(
            'Impostabile dal Riposo e applicabile da Skill, forme, Art e Open. '
                '+15% alle chance di Cenere; ogni consumo della stessa statistica '
                'pari a Livello + 1 assegna 1 Cenere.',
            'Editable from Rest and applicable by Skills, forms, Arts and Opens. '
                '+15% Ash chance; spending an amount of the same stat equal to '
                'Level + 1 awards 1 Ash.',
          ),
        ),
        onChanged: (value) {
          setState(() {
            sottoStress = value;
            sottoStressManuale = value;
            if (!value) {
              stressStatConsumptionProgress.clear();
              activeStructuredEffects.removeWhere(
                (effect) =>
                    '${effect['type'] ?? ''}' == 'stato' &&
                    '${effect['target'] ?? ''}' == 'sotto_stress',
              );
            }
            risultato = value
                ? t(
                    'Stato applicato: Sotto stress.',
                    'Condition applied: Under stress.',
                  )
                : t(
                    'Stato rimosso: Sotto stress.',
                    'Condition removed: Under stress.',
                  );
            ultimoEventoRiposo = risultato;
            aggiungiLog(risultato);
          });
          programmaSalvataggio(invalidateCaches: false);
        },
      ),
    );
  }

  Widget restPage() {
    return responsivePageList(
      pageKey: 'rest',
      maxColumns: 2,
      minColumnWidth: 330,
      masonryColumns: true,
      fullWidthIndexes: const <int>{0},
      children: [
        functionAnchor(
          'rest_root',
          sectionTitle(t('Riposo / Stati', 'Rest / Conditions')),
        ),
        gothicPanel(
          borderColor: tertiaryColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t('Ultimo evento', 'Last event'),
                style: TextStyle(
                  color: tertiaryColor,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              smallInfoText(ultimoEventoRiposo),
            ],
          ),
        ),
        restCalendarPanel(),
        restForceStatePanel(),
        restSurvivalOverviewPanel(),
        restStressStatePanel(),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            sectionTitle('Recupero e integrità dell’Art'),
            artDamageRestPanel(),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            sectionTitle(
              t('Bonus temporanei delle statistiche', 'Temporary stat bonuses'),
            ),
            restEditableGrid([
              restEditableTile(
                label: 'RES',
                value: tempResilienza,
                color: const Color(0xFF2ECC71),
                icon: Icons.favorite,
                onMinus: () =>
                    impostaBuffTemporaneo('resilienza', tempResilienza - 1),
                onPlus: () =>
                    impostaBuffTemporaneo('resilienza', tempResilienza + 1),
                onTap: () => mostraDialogValoreRiposo(
                  label: t('Resilienza temporanea', 'Temporary Resilience'),
                  value: tempResilienza,
                  onChanged: (value) =>
                      impostaBuffTemporaneo('resilienza', value),
                ),
              ),
              restEditableTile(
                label: 'VOL',
                value: tempVolonta,
                color: const Color(0xFFE74C3C),
                icon: Icons.psychology,
                onMinus: () =>
                    impostaBuffTemporaneo('volonta', tempVolonta - 1),
                onPlus: () => impostaBuffTemporaneo('volonta', tempVolonta + 1),
                onTap: () => mostraDialogValoreRiposo(
                  label: t('Volonta temporanea', 'Temporary Will'),
                  value: tempVolonta,
                  onChanged: (value) => impostaBuffTemporaneo('volonta', value),
                ),
              ),
              restEditableTile(
                label: 'MAT',
                value: tempMateria,
                color: const Color(0xFF44A7FF),
                icon: Icons.diamond,
                onMinus: () =>
                    impostaBuffTemporaneo('materia', tempMateria - 1),
                onPlus: () => impostaBuffTemporaneo('materia', tempMateria + 1),
                onTap: () => mostraDialogValoreRiposo(
                  label: t('Materia temporanea', 'Temporary Materia'),
                  value: tempMateria,
                  onChanged: (value) => impostaBuffTemporaneo('materia', value),
                ),
              ),
              restEditableTile(
                label: 'OCU',
                value: tempOculum,
                color: oculumStatFormulaColor,
                icon: Icons.visibility,
                onMinus: () => impostaBuffTemporaneo('oculum', tempOculum - 1),
                onPlus: () => impostaBuffTemporaneo('oculum', tempOculum + 1),
                onTap: () => mostraDialogValoreRiposo(
                  label: t('Oculum temporaneo', 'Temporary Oculum'),
                  value: tempOculum,
                  onChanged: (value) => impostaBuffTemporaneo('oculum', value),
                ),
              ),
            ]),
          ],
        ),
        gothicPanel(
          borderColor: primaryColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.add_circle_outline, color: primaryColor, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      t('Buff/Malus @ uniti', 'Unified @ Buffs/Debuffs'),
                      style: TextStyle(
                        color: primaryColor,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              smallInfoText(
                t(
                  'Scrivi qui bonus e malus rapidi con @. Esempi: @Difesa-¼, @Danni+1OnHit, @Vol+1=-10HP, @HP+1=Vol-1.',
                  'Write quick @ buffs and debuffs here. Examples: @Defense-¼, @Damage+1OnHit, @Will+1=-10HP, @HP+1=Will-1.',
                ),
              ),
              const SizedBox(height: 12),
              campoTesto(
                label: t(
                  'Buff/Malus e trigger testuali',
                  'Text buffs/debuffs and triggers',
                ),
                controller: buffMalusRapidiController,
                numero: false,
                maxLines: 4,
                enableCommandAutocomplete: true,
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.flash_on, size: 16),
                label: const Text('Aggiungi solo danno rapido'),
                onPressed: () async {
                  final controller = TextEditingController();
                  final value = await showDialog<int>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: const Text('Modifica rapida: danno'),
                      content: TextField(
                        controller: controller,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Danno da aggiungere',
                          hintText: 'Esempio: 10',
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Annulla'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(
                            dialogContext,
                            int.tryParse(controller.text.trim()),
                          ),
                          child: const Text('Aggiungi'),
                        ),
                      ],
                    ),
                  );
                  controller.dispose();
                  if (value == null || value == 0 || !mounted) return;
                  final command = '@Danni${value > 0 ? '+' : ''}$value';
                  setState(
                    () => buffMalusRapidiController.text =
                        '${buffMalusRapidiController.text.trim()} $command'
                            .trim(),
                  );
                  programmaSalvataggio();
                },
              ),
              const SizedBox(height: 10),
              smallInfoText(
                t(
                  'Fatica: oltre ${sogliaFaticaSenzaMalus()} stati di Cenere ricevi ${malusFaticaTiri()} ai tiri.',
                  'Fatigue: beyond ${sogliaFaticaSenzaMalus()} Ash states you receive ${malusFaticaTiri()} to rolls.',
                ),
              ),
            ],
          ),
        ),
        gothicPanel(
          borderColor: tertiaryColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t('Stati di Sopravvivenza', 'Survival Conditions'),
                style: TextStyle(
                  color: tertiaryColor,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              smallInfoText(
                t(
                  'La Cenere rappresenta stanchezza, consumo interno, fame, sete, stress fisico e corrosione dell’Oculum. Alcune attività la aumentano, il riposo la riduce.',
                  'Ash represents exhaustion, inner consumption, hunger, thirst, physical stress and Oculum corrosion. Some activities increase it, rest reduces it.',
                ),
              ),
              const SizedBox(height: 12),
              campoTesto(
                label: t('Cenere da altre fonti', 'Ash from other sources'),
                controller: cenereController,
                onChanged: (_) {
                  setState(() {
                    final svenimento = controllaCenereModificataManualmente();
                    if (svenimento == null || svenimento.trim().isEmpty) {
                      return;
                    }
                    ultimoEventoRiposo =
                        '${t('Cenere aggiornata manualmente.', 'Ash updated manually.')}\n$svenimento';
                    risultato = ultimoEventoRiposo;
                    aggiungiLog(risultato);
                  });
                },
              ),
              const SizedBox(height: 12),
              if (worldClockProgress.calendarOriginDay <= 0)
                Row(
                  children: [
                    Expanded(
                      child: campoTesto(
                        label: t('Giorni senza bisogni', 'Days without needs'),
                        controller: sessioniSenzaBisogniController,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: campoTesto(
                        label: t(
                          'Giorni senza cibo/acqua',
                          'Days without food/water',
                        ),
                        controller: giorniSenzaCiboAcquaController,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        sectionTitle(t('Bisogni', 'Needs')),
        gothicPanel(
          borderColor: primaryColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  TextButton.icon(
                    onPressed: () => recordCharacterMeal(manual: true),
                    icon: const Icon(Icons.restaurant),
                    label: Text(t('Mangia', 'Eat')),
                  ),
                  TextButton.icon(
                    onPressed: () => satisfyPersonalNeed('water'),
                    icon: const Icon(Icons.water_drop),
                    label: Text(t('Bevi', 'Drink')),
                  ),
                  TextButton.icon(
                    onPressed: mangiaEBevi,
                    icon: const Icon(Icons.restaurant_menu),
                    label: Text(t('Mangia e Bevi', 'Eat and Drink')),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              personalNeedsSummary(),
              smallInfoText(
                t(
                  'Due pasti in fasce diverse della giornata. Un pasto può valere come Riposo Breve ogni 4 h 30 del tempo di campagna.',
                  'Eat in both meal windows each day. A meal can count as a Short Rest every 4 h 30 of campaign time.',
                ),
              ),
            ],
          ),
        ),
        sectionTitle(t('Riposi', 'Rests')),
        gothicPanel(
          borderColor: tertiaryColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              smallInfoText(
                t(
                  'Il riposo breve è utile per recuperare parte delle penalità, ma non cancella completamente il peso della giornata. Il riposo lungo porta gli HP ad almeno il 75% del massimale.',
                  'Short rest helps recover part of the penalties, but it does not fully erase the weight of the day. Long rest brings HP to at least 75% of maximum.',
                ),
              ),
              const SizedBox(height: 12),
              restButton(
                label: t('Riposo Breve', 'Short Rest'),
                icon: Icons.nightlight_round,
                color: secondaryColor,
                onPressed: () => requestWorldPartyRest(longRest: false),
              ),
              const SizedBox(height: 10),
              restButton(
                label: t(
                  'Dormire — minimo 90 minuti',
                  'Sleep — minimum 90 minutes',
                ),
                icon: Icons.hotel,
                color: tertiaryColor,
                onPressed: () => requestWorldPartyRest(longRest: true),
              ),
            ],
          ),
        ),
        sectionTitle(t('Attività Pesanti', 'Heavy Activities')),
        gothicPanel(
          borderColor: tertiaryColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              smallInfoText(
                t(
                  'Queste attività consumano temporaneamente il personaggio. Servono per raccolta, pesca, caccia, forgiatura o creazioni rituali.',
                  'These activities temporarily consume the character. They are used for gathering, fishing, hunting, forging or ritual crafting.',
                ),
              ),
              const SizedBox(height: 12),
              restButton(
                label: t(
                  'Raccolta / Pesca / Caccia: -1 Volontà, +1 Cenere',
                  'Gathering / Fishing / Hunting: -1 Will, +1 Ash',
                ),
                icon: Icons.forest,
                color: secondaryColor,
                onPressed: attivitaRaccoltaPescaCaccia,
              ),
              const SizedBox(height: 10),
              restButton(
                label: t(
                  'Forgiatura: scegli ricetta e materiali',
                  'Forging: choose recipe and materials',
                ),
                icon: Icons.hardware,
                color: primaryColor,
                onPressed: () => refreshOculumHome(
                  () => paginaCorrente = _OculumHomePageState.recipesPageIndex,
                ),
              ),
            ],
          ),
        ),
        gothicPanel(
          borderColor: primaryColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t('Consumo registrato', 'Recorded consumption'),
                style: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 8),
              restEditableGrid([
                restEditableTile(
                  label: t('RES spesa', 'Spent RES'),
                  value: raccoltaResilienzaSpesa,
                  color: const Color(0xFF2ECC71),
                  icon: Icons.favorite_border,
                  allowNegative: false,
                  onMinus: () => modificaConsumoRegistrato('resilienza', -1),
                  onPlus: () => modificaConsumoRegistrato('resilienza', 1),
                  onTap: () => mostraDialogValoreRiposo(
                    label: t('Resilienza spesa', 'Spent Resilience'),
                    value: raccoltaResilienzaSpesa,
                    onChanged: (value) =>
                        impostaConsumoRegistrato('resilienza', value),
                  ),
                ),
                restEditableTile(
                  label: t('VOL spesa', 'Spent VOL'),
                  value: raccoltaVolontaSpesa,
                  color: const Color(0xFFE74C3C),
                  icon: Icons.psychology_alt,
                  allowNegative: false,
                  onMinus: () => modificaConsumoRegistrato('volonta', -1),
                  onPlus: () => modificaConsumoRegistrato('volonta', 1),
                  onTap: () => mostraDialogValoreRiposo(
                    label: t('Volonta spesa', 'Spent Will'),
                    value: raccoltaVolontaSpesa,
                    onChanged: (value) =>
                        impostaConsumoRegistrato('volonta', value),
                  ),
                ),
                restEditableTile(
                  label: t('MAT spesa', 'Spent MAT'),
                  value: raccoltaMateriaSpesa,
                  color: const Color(0xFF44A7FF),
                  icon: Icons.diamond_outlined,
                  allowNegative: false,
                  onMinus: () => modificaConsumoRegistrato('materia', -1),
                  onPlus: () => modificaConsumoRegistrato('materia', 1),
                  onTap: () => mostraDialogValoreRiposo(
                    label: t('Materia spesa', 'Spent Materia'),
                    value: raccoltaMateriaSpesa,
                    onChanged: (value) =>
                        impostaConsumoRegistrato('materia', value),
                  ),
                ),
                restEditableTile(
                  label: t('OCU speso', 'Spent OCU'),
                  value: raccoltaOculumSpesa,
                  color: oculumStatFormulaColor,
                  icon: Icons.visibility_outlined,
                  allowNegative: false,
                  onMinus: () => modificaConsumoRegistrato('oculum', -1),
                  onPlus: () => modificaConsumoRegistrato('oculum', 1),
                  onTap: () => mostraDialogValoreRiposo(
                    label: t('Oculum speso', 'Spent Oculum'),
                    value: raccoltaOculumSpesa,
                    onChanged: (value) =>
                        impostaConsumoRegistrato('oculum', value),
                  ),
                ),
              ]),
              const SizedBox(height: 14),
              restButton(
                label: t(
                  'Reset Buff/Debuff Temporanei',
                  'Reset Temporary Buffs/Debuffs',
                ),
                icon: Icons.restart_alt,
                color: Colors.grey.shade700,
                onPressed: resetBuffDebuffTemporanei,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // =====================================================
  // RISORSE
  // =====================================================

  Widget obserStoneIcon() {
    return SizedBox(
      width: 44,
      height: 44,
      child: Image.asset(
        'assets/oculum/obser.png',
        cacheWidth: oculumImageCacheDimension(context, 44, max: 160),
        cacheHeight: oculumImageCacheDimension(context, 44, max: 160),
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => CustomPaint(
          size: const Size(44, 44),
          painter: ObserStonePainter(
            primaryColor: primaryColor,
            secondaryColor: secondaryColor,
            tertiaryColor: tertiaryColor,
          ),
        ),
      ),
    );
  }

  Widget resourceCounter({
    required String title,
    required String subtitle,
    required TextEditingController controller,
    required IconData icon,
    required Color color,
    int? cap,
    VoidCallback? onUse,
    VoidCallback? onAltUse,
    String? useLabel,
    String? altUseLabel,
    Widget? customIcon,
    bool isMasterControl = false,
  }) {
    bool canEdit = !isMasterControl || haPermessiMaster;
    final current = leggiNumero(controller);
    final isFull = cap != null && cap > 0 && current >= cap;
    final activeColor = isFull ? Colors.redAccent : color;

    return gothicPanel(
      borderColor: activeColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              customIcon ?? Icon(icon, color: activeColor, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: activeColor,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                cap == null ? controller.text : '${controller.text}/$cap',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: isFull ? Colors.redAccent : Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          smallInfoText(subtitle),
          if (canEdit) ...[
            const SizedBox(height: 12),
            campoTesto(
              label: t('Modifica rapidamente', 'Quick edit'),
              controller: controller,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => modificaRisorsa(controller, -1),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent.shade700,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('-1'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => modificaRisorsa(controller, 1),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: color,
                      foregroundColor: color.computeLuminance() > 0.45
                          ? Colors.black
                          : Colors.white,
                    ),
                    child: const Text('+1'),
                  ),
                ),
              ],
            ),
          ],
          if (onUse != null) ...[
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: onUse,
              icon: const Icon(Icons.auto_awesome),
              style: ElevatedButton.styleFrom(
                backgroundColor: secondaryColor,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(44),
              ),
              label: Text(useLabel ?? t('Usa', 'Use')),
            ),
          ],
          if (onAltUse != null) ...[
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: onAltUse,
              icon: const Icon(Icons.call_split),
              style: ElevatedButton.styleFrom(
                backgroundColor: tertiaryColor,
                foregroundColor: tertiaryColor.computeLuminance() > 0.45
                    ? Colors.black
                    : Colors.white,
                minimumSize: const Size.fromHeight(44),
              ),
              label: Text(altUseLabel ?? t('Alternativa', 'Alternative')),
            ),
          ],
        ],
      ),
    );
  }

  Widget fortunaResourcePanel() {
    const color = Color(0xFF9BE564);
    return gothicPanel(
      borderColor: color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome, color: color, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  t('Fortuna magica', 'Magical Luck'),
                  style: const TextStyle(
                    color: color,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                '$fortuna',
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          smallInfoText(
            t(
              'Ogni punto posseduto aggiunge sempre +1 a Fortuna. Ogni doppio critico positivo concede +1 Fortuna magica. Puoi spenderla con gli usi previsti.',
              'Each point held always adds +1 to Luck. Each positive double critical grants +1 Magical Luck. It can be spent by its available uses.',
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () => modificaFortuna(-1),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent.shade700,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('-1'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => modificaFortuna(1),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: color,
                    foregroundColor: Colors.black,
                  ),
                  child: const Text('+1'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: fortuna > 0 ? usaFortunaRapida : null,
            icon: const Icon(Icons.add_task),
            style: ElevatedButton.styleFrom(
              backgroundColor: secondaryColor,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(44),
            ),
            label: Text(t('Usa Fortuna magica', 'Use Magical Luck')),
          ),
          magicalLuckRollToggle(),
        ],
      ),
    );
  }

  String get _inspirationPanelTitle => identityIsChaos
      ? t('Ispirazioni, Fortuna e Chaos', 'Inspirations, Luck and Chaos')
      : t(
          'Ispirazioni, Fortuna e Patto del Fato',
          'Inspirations, Luck and Fate Pact',
        );

  Widget inspirationAndFateAccessPanel() => gothicPanel(
    borderColor: Colors.amber,
    child: ListTile(
      leading: const Icon(Icons.lightbulb_outline, color: Colors.amber),
      title: Text(_inspirationPanelTitle),
      subtitle: Text(
        'Base ${leggiNumero(ispirazioniController)} · Super ${leggiNumero(superIspirazioniController)} · Oculum ${leggiNumero(ispirazioniOculumController)} · Fortuna $fortuna',
      ),
      trailing: const Icon(Icons.open_in_new),
      onTap: showInspirationAndFatePage,
    ),
  );

  Future<void> showInspirationAndFatePage() => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      title: Text(_inspirationPanelTitle),
      content: SizedBox(
        width: min(880, MediaQuery.sizeOf(dialogContext).width - 48),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: ispirazioniController,
              builder: (context, value, child) => resourceCounter(
                title: 'Ispirazioni',
                subtitle:
                    'Ritira un tiro non critico; si ottengono tramite roleplay, diario e scelte coerenti.',
                controller: ispirazioniController,
                icon: Icons.lightbulb,
                color: Colors.amber,
                cap: inspirationCap('base'),
              ),
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: superIspirazioniController,
              builder: (context, value, child) => resourceCounter(
                title: 'Super Ispirazioni',
                subtitle:
                    'Ritira anche un tiro critico. Sono riservate ai momenti narrativi importanti.',
                controller: superIspirazioniController,
                icon: Icons.flash_on,
                color: Colors.orangeAccent,
                cap: inspirationCap('super'),
              ),
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: ispirazioniOculumController,
              builder: (context, value, child) => resourceCounter(
                title: 'Ispirazioni Oculum',
                subtitle:
                    'Su un critico negativo: 50% di convertirlo in positivo; oppure convertine una in 2 base.',
                controller: ispirazioniOculumController,
                icon: Icons.visibility,
                color: primaryColor,
                cap: inspirationCap('oculum'),
                onAltUse: convertiIspirazioneOculum,
                altUseLabel: 'Converti in 2 base',
              ),
            ),
            inspirationLimitsPanel(),
            LayoutBuilder(
              builder: (context, constraints) {
                final fate = gothicPanel(
                  child: ListTile(
                    leading: Icon(Icons.auto_awesome, color: primaryColor),
                    title: Text(
                      identityIsChaos
                          ? 'Ispirazione del Chaos'
                          : 'Patto del Fato',
                    ),
                    subtitle: Text(
                      identityIsChaos
                          ? 'Ogni 9 ore: 20% nessuna, 50% base, 20% Super, 10% Oculum.'
                          : fatePactUsed
                          ? 'Già usato. Vale una volta per personaggio.'
                          : 'Disponibile nel risultato di un tiro fallito.',
                    ),
                  ),
                );
                if (constraints.maxWidth < 600) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [fortunaResourcePanel(), fate],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: fortunaResourcePanel()),
                    const SizedBox(width: 8),
                    Expanded(child: fate),
                  ],
                );
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Chiudi'),
        ),
      ],
    ),
  );

  Widget schivataOculumResourcePanel() {
    final available = schivateOculumDisponibili();
    final canEdit = puoModificareSchivateOculum;
    return gothicPanel(
      borderColor: eyePupilGlowColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.visibility, color: eyePupilGlowColor, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  t('Schivata Oculum', 'Oculum Dodge'),
                  style: TextStyle(
                    color: eyePupilGlowColor,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              GestureDetector(
                onSecondaryTap: canEdit
                    ? modificaSchivateOculumDaTastiera
                    : null,
                onLongPress: canEdit ? modificaSchivateOculumDaTastiera : null,
                child: Tooltip(
                  triggerMode: TooltipTriggerMode.manual,
                  message: t(
                    'Tieni premuto o usa il tasto destro per modificare le Schivate',
                    'Hold or right-click to edit dodges',
                  ),
                  child: Text(
                    '$available',
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          smallInfoText(
            t(
              'Spendi una carica quando prepari la Schivata. La riduzione si applica al prossimo danno.',
              'You spend one charge when you prepare the dodge. The reduction applies to the next damage.',
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: smallInfoText(
                  t('Modifica rapida', 'Quick edit'),
                  color: eyePupilGlowColor,
                ),
              ),
              IconButton.filledTonal(
                tooltip: t('Rimuovi una schivata', 'Remove one dodge'),
                onPressed: canEdit && available > 0
                    ? () => modificaSchivateOculumRapide(-1)
                    : null,
                icon: const Icon(Icons.remove),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: t('Aggiungi una schivata', 'Add one dodge'),
                onPressed: canEdit
                    ? () => modificaSchivateOculumRapide(1)
                    : null,
                icon: const Icon(Icons.add),
              ),
              IconButton.filledTonal(
                tooltip: t('Imposta Schivate', 'Set dodges'),
                onPressed: canEdit ? modificaSchivateOculumDaTastiera : null,
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: canEdit && available > 0
                ? mostraMenuSchivataOculum
                : null,
            icon: const Icon(Icons.visibility),
            style: ElevatedButton.styleFrom(
              backgroundColor: eyePupilGlowColor,
              foregroundColor: eyePupilGlowColor.computeLuminance() > 0.45
                  ? Colors.black
                  : Colors.white,
              minimumSize: const Size.fromHeight(44),
            ),
            label: Text(t('Prepara Schivata', 'Prepare Dodge')),
          ),
        ],
      ),
    );
  }

  Widget schivataOculumActionButton() => GestureDetector(
    key: const ValueKey('mobile-dodge'),
    onSecondaryTap: puoModificareSchivateOculum
        ? modificaSchivateOculumDaTastiera
        : null,
    onLongPress: puoModificareSchivateOculum
        ? modificaSchivateOculumDaTastiera
        : null,
    child: OculumSurfaceButton(
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          backgroundColor: eyePupilGlowColor.withValues(alpha: .12),
          foregroundColor: eyePupilGlowColor,
          side: BorderSide(color: eyePupilGlowColor.withValues(alpha: .72)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        ),
        onPressed: puoModificareSchivateOculum
            ? mostraMenuSchivataOculum
            : null,
        icon: const Icon(Icons.visibility_outlined),
        label: Text('${t('Schivata', 'Dodge')} ${schivateOculumDisponibili()}'),
      ),
    ),
  );

  Widget schivataOculumQuickStatTile() => quickStatTile(
    label: t('Schivata Oculum', 'Oculum Dodge'),
    value: '${schivateOculumDisponibili()}',
    valueBuilder: () => '${schivateOculumDisponibili()}',
    icon: Icons.visibility,
    color: eyePupilGlowColor,
    conditionTarget: OculumConditionTarget.combattimento,
    onTap: puoModificareSchivateOculum ? mostraMenuSchivataOculum : null,
    onContextMenu: puoModificareSchivateOculum
        ? modificaSchivateOculumDaTastiera
        : null,
  );

  Widget oculumRollSpendPanel() {
    final cap = oculumTiroSpendCap();
    final prepared = oculumTiroPreparato();
    final ruleCap = oculumTiroLimiteRegola();
    return gothicPanel(
      borderColor: primaryColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.ads_click, color: primaryColor, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  t('Potenziamento', 'Empowerment'),
                  style: TextStyle(
                    color: primaryColor,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                '$prepared/$cap',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          smallInfoText(
            t(
              'Prepara punti Oculum per il prossimo tiro fight: 1 punto ogni 3 livelli, massimo 3 ogni 3 Gradi. Al livello 9 senza Grado arrivi a 3. Ogni punto dà +3 al tiro; se attacchi aggiunge anche +2 Danni per punto.',
              'Prepare Oculum for the next fight roll: 1 point every 3 levels, max 3 every 3 Grades. At level 9 without Grade you reach 3. Each point adds +3 to the roll and, on attacks, +2 damage.',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            t(
              'Limite regola: $ruleCap | Oculum attuale: ${oculumTotale()}',
              'Rule cap: $ruleCap | Current Oculum: ${oculumTotale()}',
            ),
            style: const TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: prepared > 0
                      ? () => preparaOculumTiroDelta(-1)
                      : null,
                  child: const Text('-1'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: campoTesto(
                  label: t('Preparati', 'Prepared'),
                  controller: oculumTiroController,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: prepared < cap
                      ? () => preparaOculumTiroDelta(1)
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: primaryColor.computeLuminance() > 0.45
                        ? Colors.black
                        : Colors.white,
                  ),
                  child: const Text('+1'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget folliaResourcePanel() {
    final value = follia();
    final encounterChance = folliaIncontroPercentuale();
    final totalDamage = folliaDannoConvertibile(totale: true);
    final partialDamage = folliaDannoConvertibile();
    return gothicPanel(
      borderColor: Colors.purpleAccent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.psychology_alt,
                color: Colors.purpleAccent,
                size: 30,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  t('Follia', 'Madness'),
                  style: const TextStyle(
                    color: Colors.purpleAccent,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                '$value',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          smallInfoText(
            t(
              'Fa vedere e toccare il soprannaturale, ma gli Incubi notano il personaggio. Se non hai Illness Art, ogni tick preso infligge 1 danno. Mangiare o riposare rimuove 1 tick.',
              'Lets the character see and touch the supernatural, but Nightmares notice them. Without Illness Art, each gained tick deals 1 damage. Eating or resting removes 1 tick.',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            t(
              'Chance errati: $encounterChance% | Danno convertibile: $partialDamage parziale / $totalDamage totale',
              'Wrong-ghost chance: $encounterChance% | Convertible damage: $partialDamage partial / $totalDamage total',
            ),
            style: const TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: folliaDaMostri,
            onChanged: (value) {
              setState(() => folliaDaMostri = value);
              programmaSalvataggio();
            },
            title: Text(t('Follia data da mostri', 'Madness from monsters')),
            subtitle: Text(
              t(
                'Sblocca gli errati nel generatore Master se il party ha almeno 1 Follia.',
                'Unlocks wrong ghosts in the Master generator if the party has at least 1 Madness.',
              ),
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: illnessArtSbloccata,
            onChanged: (value) {
              setState(() => illnessArtSbloccata = value);
              programmaSalvataggio();
            },
            title: const Text('Illness Art'),
            subtitle: Text(
              t(
                'Non subisci il danno passivo, ma la Follia guadagnata raddoppia e aumenta la frequenza degli incontri piu forti.',
                'You avoid passive damage, but gained Madness doubles and stronger encounters become more frequent.',
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            key: ValueKey('madness-days-${sheetTagAt(schedaCorrente)}'),
            initialValue: '${readIntValue(planarState['madnessDays'])}',
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Giorni di Follia',
              helperText:
                  'Strana Presenza: almeno 2 Follia oppure dal giorno 37.',
            ),
            onChanged: (text) {
              planarState['madnessDays'] = max(0, int.tryParse(text) ?? 0);
              programmaSalvataggio();
            },
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: () => modificaFollia(1),
                icon: const Icon(Icons.add),
                label: const Text('+1'),
              ),
              ElevatedButton.icon(
                onPressed: () => modificaFollia(1, daMostro: true),
                icon: const Icon(Icons.visibility_off),
                label: Text(t('+1 da mostro', '+1 from monster')),
              ),
              OutlinedButton.icon(
                onPressed: value > 0 ? () => modificaFollia(-1) : null,
                icon: const Icon(Icons.restaurant),
                label: Text(t('Mangia/Riposa -1', 'Eat/Rest -1')),
              ),
            ],
          ),
          if (rebirthato) ...[
            const SizedBox(height: 8),
            smallInfoText(
              t(
                'Nota Rinato: l immunita fino al precedente massimo stato di forza resta gestita dal Master sul limite narrativo.',
                'Reborn note: immunity up to the previous maximum force state remains Master-managed on the narrative threshold.',
              ),
              color: Colors.white54,
            ),
          ],
        ],
      ),
    );
  }

  Widget karmaPanel() {
    final karma = karmaTotale();

    return gothicPanel(
      borderColor: coloreBordoKarma(karma),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'KARMA',
            style: TextStyle(
              color: coloreTestoKarma(karma),
              fontSize: 28,
              fontWeight: FontWeight.w900,
              letterSpacing: 3,
              shadows: ombraKarma(karma),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${t('Karma base', 'Base Karma')}: ${karmaController.text}   '
            '${t('Karma titoli', 'Title Karma')}: ${karmaTitoli()}   '
            '${t('Totale', 'Total')}: $karma',
            style: TextStyle(
              color: Colors.grey.shade200,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          smallInfoText(descrizioneKarmaVisivo(karma)),
          const SizedBox(height: 12),
          campoTesto(
            label: t('Karma base manuale', 'Manual base Karma'),
            controller: karmaController,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () => modificaKarmaBase(-1),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7A1026),
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('-1'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => modificaKarmaBase(1),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: tertiaryColor,
                    foregroundColor: tertiaryColor.computeLuminance() > 0.45
                        ? Colors.black
                        : Colors.white,
                  ),
                  child: const Text('+1'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget inspirationLimitsPanel() {
    Widget row(String type, TextEditingController controller) {
      final cap = inspirationCap(type);
      final current = leggiNumero(controller);
      final full = current >= cap;
      return Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.20),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: full ? Colors.redAccent : Colors.white24),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '${inspirationLabelForType(type)}: $current/$cap',
                style: TextStyle(
                  color: full ? Colors.redAccent : Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: current > 0
                  ? () => convertiIspirazioneInRicompense(type)
                  : null,
              icon: const Icon(Icons.currency_exchange, size: 16),
              label: Text(t('Converti 1', 'Convert 1')),
            ),
          ],
        ),
      );
    }

    return gothicPanel(
      borderColor: Colors.amber,
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t(
              'Limiti e conversioni Ispirazioni',
              'Inspiration caps and conversions',
            ),
            style: const TextStyle(
              color: Colors.amber,
              fontWeight: FontWeight.w900,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          smallInfoText(
            t(
              'Gli extra oltre il massimale diventano automaticamente Obser, Ascension Dust e Fortuna in base alla difficolta.',
              'Extras beyond the cap automatically become Obser, Ascension Dust and Luck based on difficulty.',
            ),
          ),
          const SizedBox(height: 8),
          row('base', ispirazioniController),
          const SizedBox(height: 8),
          row('super', superIspirazioniController),
          const SizedBox(height: 8),
          row('oculum', ispirazioniOculumController),
        ],
      ),
    );
  }

  Widget resourcesPage() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) normalizeInspirationOverflow(silent: true);
    });

    return responsivePageList(
      pageKey: 'resources',
      maxColumns: 3,
      minColumnWidth: 290,
      masonryColumns: true,
      fullWidthIndexes: const <int>{0},
      children: [
        functionAnchor(
          'resources_root',
          sectionTitle(t('Risorse', 'Resources')),
        ),
        resourceCounter(
          title: 'Obser',
          subtitle: t(
            'Gli Obser non sono semplici soldi: sono pietre o monete con inciso un occhio. Possono rappresentare commercio, potere, memoria e valore rituale.',
            'Obser are not simple coins: they are stones or coins engraved with an eye. They can represent trade, power, memory and ritual value.',
          ),
          controller: obserController,
          icon: Icons.monetization_on,
          color: tertiaryColor,
          customIcon: obserStoneIcon(),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            resourceCounter(
              title: 'Ascension Dust',
              subtitle: t(
                'Polvere magica per forgiare e potenziare oggetti o poteri. Drop naturale 18–20: +1 Dust, massimo 3 per Riposo Lungo. Ottenute: $ascensionDustDropSinceLongRest/3.',
                'Magical dust for forging and empowering items or powers. Natural Drop 18–20: +1 Dust, up to 3 per Long Rest. Earned: $ascensionDustDropSinceLongRest/3.',
              ),
              controller: ascensionDustController,
              icon: Icons.grain,
              color: primaryColor,
              onUse: mostraPotenziaAscensionDust,
              useLabel: t('Potenzia', 'Empower'),
              onAltUse: mostraPotenziaOculusAscensionDust,
              altUseLabel: t('Potenzia Oculus', 'Empower Oculus'),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t(
                      'Combattimento: ${ascensionDustCombat.used}/3 Dust per sessione. Scegli solo Attacco (VC) o Difesa: +2 per Dust, di cui +1 permanente. Il resto termina al Riposo Lungo.',
                      'Combat: ${ascensionDustCombat.used}/3 Dust per session. Choose only Attack (VC) or Defense: +2 per Dust, including +1 permanent. The rest ends on Long Rest.',
                    ),
                  ),
                  Text(
                    'Dust · ATK +${ascensionDustCombat.attackBonus} (${ascensionDustCombat.permanentAttack} permanente) · DIF +${ascensionDustCombat.defenseBonus} (${ascensionDustCombat.permanentDefense} permanente)',
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed:
                            ascensionDustCombat.remaining > 0 &&
                                leggiNumero(ascensionDustController) > 0
                            ? mostraPotenziaCombattimentoDust
                            : null,
                        icon: const Icon(Icons.upgrade),
                        label: Text(
                          t('Potenzia combattimento', 'Empower combat'),
                        ),
                      ),
                      TextButton(
                        onPressed: mostraNuovaSessioneDust,
                        child: Text(
                          t('Nuova sessione Dust', 'New Dust session'),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: leggiNumero(ascensionDustController) > 0
                            ? mostraAscensionDustExperience
                            : null,
                        icon: const Icon(Icons.auto_awesome),
                        label: const Text('Converti in EXP'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        inspirationAndFateAccessPanel(),
        schivataOculumResourcePanel(),
        oculumRollSpendPanel(),
        folliaResourcePanel(),
        karmaPanel(),
        diceResultPanel(),
      ],
    );
  }

  // =====================================================
  // MASTER
  // =====================================================

  Widget onlineStatusPanel({bool compatto = false}) {
    final online = onlineDisponibile;
    final color = online ? Colors.greenAccent : Colors.orangeAccent;

    return gothicPanel(
      borderColor: color,
      padding: EdgeInsets.all(compatto ? 12 : 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(online ? Icons.public : Icons.public_off, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  online
                      ? t('Online disponibile', 'Online available')
                      : t('Modalità offline', 'Offline mode'),
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w900,
                    fontSize: compatto ? 16 : 18,
                  ),
                ),
                const SizedBox(height: 6),
                smallInfoText(
                  online
                      ? t(
                          'I servizi live possono essere provati. Schede, tag e party restano salvati anche in locale.',
                          'Live services can be tried. Sheets, tags and party also remain saved locally.',
                        )
                      : t(
                          'Nessuna connessione verificata: la pagina Online resta aperta, ma realtime e relay possono mostrare errore finche la rete non risponde.',
                          'No verified connection: the Online page stays open, but realtime and relay may show errors until the network responds.',
                        ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: t('Ricontrolla connessione', 'Recheck connection'),
            onPressed: controllaConnessioneOnline,
            icon: onlineCheckInCorso
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: color,
                    ),
                  )
                : Icon(Icons.refresh, color: color),
          ),
        ],
      ),
    );
  }

  Widget masterPartyAvatar(int index, {double size = 58}) {
    final raw = index >= 0 && index < schedePersonaggio.length
        ? '${schedePersonaggio[index]['immaginePersonaggioBase64'] ?? ''}'
        : '';
    final name = nomeSchedaPersonaggio(index);
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();

    return Container(
      width: size + 8,
      height: size + 8,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: tertiaryColor.withValues(alpha: 0.18),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
      child: ClipPath(
        clipper: const HexagonClipper(),
        child: Container(
          color: secondaryColor,
          padding: const EdgeInsets.all(3),
          child: ClipPath(
            clipper: const HexagonClipper(),
            child: Container(
              color: const Color(0xFF0B0D14),
              child: raw.isEmpty
                  ? Center(
                      child: Text(
                        initial,
                        style: TextStyle(
                          color: primaryColor,
                          fontSize: size * 0.34,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    )
                  : OculumAsyncPortrait(
                      key: ValueKey('portrait_$raw'),
                      raw: raw,
                      cache: decodedImageBase64Cache,
                      fallback: Center(
                        child: Text(
                          initial,
                          style: TextStyle(color: primaryColor),
                        ),
                      ),
                      cacheSide: oculumImageCacheDimension(
                        context,
                        size,
                        max: 256,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget masterPartyHexBadge(int index) {
    final selected = sheetInMasterPartyAt(index);

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => apriSchedaDaParty(index),
      child: SizedBox(
        width: 86,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              alignment: Alignment.bottomRight,
              children: [
                masterPartyAvatar(index),
                Container(
                  decoration: BoxDecoration(
                    color: selected ? Colors.greenAccent : Colors.black87,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Icon(
                    selected ? Icons.check : Icons.add,
                    color: selected ? Colors.black : primaryColor,
                    size: 18,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              nomeSchedaPersonaggio(index),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 11,
              ),
            ),
            Text(
              sheetTagAt(index),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: tertiaryColor,
                fontWeight: FontWeight.bold,
                fontSize: 9,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget masterPartyQuickRolls(int index) {
    final rolls = [
      ('resilienza', 'RES'),
      ('volonta', 'VOL'),
      ('materia', 'MAT'),
      ('oculum', 'OCU'),
      ('vc', 'VC'),
      ('cm', 'CM'),
      ('iniziativa', 'INI'),
    ];

    final aid = companionAidCountAt(index);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        if (aid > 0)
          OutlinedButton.icon(
            onPressed: () => armCompanionAid(index),
            icon: const Icon(Icons.handshake, size: 16),
            label: Text('Aiuto +$aid'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(44, 34),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              foregroundColor: tertiaryColor,
              side: BorderSide(color: tertiaryColor.withValues(alpha: 0.65)),
            ),
          ),
        for (final roll in rolls)
          OutlinedButton(
            onPressed: () => tiraSchedaMasterParty(index, roll.$1),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(44, 34),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              foregroundColor: primaryColor,
              side: BorderSide(color: primaryColor.withValues(alpha: 0.45)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              roll.$2,
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11),
            ),
          ),
      ],
    );
  }

  Widget masterPartySheetCard(int index) {
    final inParty = sheetInMasterPartyAt(index);
    final side = sheetSideAt(index);
    final sideColor = side == 'enemy'
        ? Colors.redAccent
        : side == 'neutral'
        ? Colors.orangeAccent
        : Colors.greenAccent;
    final sideOverride =
        '${schedePersonaggio[index]['masterSideOverride'] ?? ''}'.trim();

    return gothicPanel(
      borderColor: inParty ? sideColor : primaryColor,
      padding: const EdgeInsets.all(12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 520;
          final avatar = masterPartyHexBadge(index);
          final details = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${nomeSchedaPersonaggio(index)} • ${tipoSchedaPersonaggio(index)}',
                style: TextStyle(
                  color: inParty ? sideColor : tertiaryColor,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              smallInfoText(
                'Tag ${sheetTagAt(index)} • Lv ${sheetIntValueAt(index, 'livello')} • Grado ${sheetIntValueAt(index, 'grado')}',
              ),
              const SizedBox(height: 6),
              Chip(
                label: Text(
                  '${masterInitiativeSideLabel(side)}${sideOverride.isEmpty ? ' / Auto' : ''}',
                ),
                backgroundColor: sideColor.withValues(alpha: 0.14),
                side: BorderSide(color: sideColor.withValues(alpha: 0.72)),
                labelStyle: TextStyle(
                  color: sideColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              masterSheetMiniSummary(index),
              const SizedBox(height: 10),
              masterPartyQuickRolls(index),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => apriSchedaDaParty(index),
                    icon: const Icon(Icons.edit),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: secondaryColor,
                      foregroundColor: primaryColor,
                    ),
                    label: Text(t('Modifica scheda', 'Edit sheet')),
                  ),
                  if (side != 'enemy')
                    ElevatedButton.icon(
                      onPressed: () => setSheetSideOverride(index, 'enemy'),
                      icon: const Icon(Icons.flash_on),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent.shade700,
                        foregroundColor: Colors.white,
                      ),
                      label: Text(t('Segna nemico', 'Mark enemy')),
                    ),
                  if (side != 'ally')
                    ElevatedButton.icon(
                      onPressed: () => setSheetSideOverride(index, 'ally'),
                      icon: const Icon(Icons.shield),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.greenAccent.shade700,
                        foregroundColor: Colors.black,
                      ),
                      label: Text(t('Segna alleato', 'Mark ally')),
                    ),
                  if (sideOverride.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () => setSheetSideOverride(index, ''),
                      icon: const Icon(Icons.auto_fix_high),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: primaryColor,
                        side: BorderSide(
                          color: primaryColor.withValues(alpha: 0.55),
                        ),
                      ),
                      label: Text(t('Auto lato', 'Auto side')),
                    ),
                  ElevatedButton.icon(
                    onPressed: () => cambiaSchedaMasterParty(index, !inParty),
                    icon: Icon(inParty ? Icons.group_remove : Icons.group_add),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: inParty
                          ? Colors.redAccent.shade700
                          : tertiaryColor,
                      foregroundColor: inParty
                          ? Colors.white
                          : tertiaryColor.computeLuminance() > 0.45
                          ? Colors.black
                          : Colors.white,
                    ),
                    label: Text(
                      inParty
                          ? t('Togli dal party', 'Remove from party')
                          : t('Aggiungi al party', 'Add to party'),
                    ),
                  ),
                  if (inParty)
                    ElevatedButton.icon(
                      onPressed: () => requestKickSheet(
                        targetId: sheetTagAt(index),
                        targetName: nomeSchedaPersonaggio(index),
                        sheetIndex: index,
                      ),
                      icon: const Icon(Icons.person_remove),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        foregroundColor: Colors.white,
                      ),
                      label: Text(t('Kicka', 'Kick')),
                    ),
                ],
              ),
            ],
          );

          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: avatar),
                const SizedBox(height: 10),
                details,
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              avatar,
              const SizedBox(width: 14),
              Expanded(child: details),
            ],
          );
        },
      ),
    );
  }

  Widget initiativeTokenAvatar(
    Map<String, dynamic> token, {
    double? sizeOverride,
  }) {
    final size = sizeOverride ?? masterInitiativeTokenSize(token).toDouble();
    final color = oculumTokenTeamColor(token);
    return OculumTokenFrame(
      size: size,
      color: color,
      child: _tokenPicture(token, size: size, color: color, map: false),
    );
  }

  Future<void> showInitiativeTokenPortrait(Map<String, dynamic> token) async {
    final name = oculumReferenceEncounterTokenName(token);
    final side = MediaQuery.sizeOf(context);
    final dimension = min(720.0, min(side.width - 48, side.height - 160));
    if (dimension <= 0) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      style: Theme.of(dialogContext).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: t('Chiudi', 'Close'),
                    onPressed: () => Navigator.pop(dialogContext),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              SizedBox.square(
                dimension: dimension,
                child: _tokenPicture(
                  token,
                  size: dimension,
                  color: oculumTokenTeamColor(token),
                  map: false,
                  full: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget masterInitiativeTokenSizeControl(int index, {required bool compact}) {
    if (index < 0 || index >= masterInitiativeTokens.length) {
      return const SizedBox.shrink();
    }
    final size = masterInitiativeTokenSize(masterInitiativeTokens[index]);
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: t('Rimpicciolisci token', 'Shrink token'),
            onPressed: size <= 36
                ? null
                : () => adjustMasterInitiativeTokenSize(index, -6),
            constraints: const BoxConstraints.tightFor(width: 32, height: 32),
            padding: EdgeInsets.zero,
            icon: const Icon(Icons.remove_circle_outline, size: 18),
          ),
          Text(
            compact ? '$size' : '${t('Token', 'Token')} $size',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          IconButton(
            tooltip: t('Ingrandisci token', 'Enlarge token'),
            onPressed: size >= 96
                ? null
                : () => adjustMasterInitiativeTokenSize(index, 6),
            constraints: const BoxConstraints.tightFor(width: 32, height: 32),
            padding: EdgeInsets.zero,
            icon: const Icon(Icons.add_circle_outline, size: 18),
          ),
        ],
      ),
    );
  }

  Widget masterInitiativeReactionCounterControl(
    int index, {
    required bool compact,
  }) {
    if (index < 0 || index >= masterInitiativeTokens.length) {
      return const SizedBox.shrink();
    }
    final token = masterInitiativeTokens[index];
    final maxNormal = masterInitiativeReactionMax(token);
    final usedNormal = masterInitiativeReactionUsed(token);
    final maxFast = masterInitiativeFastReactionMax(token);
    final usedFast = masterInitiativeFastReactionUsedThisTurn(token);

    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: Colors.orangeAccent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.orangeAccent.withValues(alpha: 0.65)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: t('Togli una reazione', 'Remove one reaction'),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 28, height: 32),
            onPressed: () => modificaMasterInitiativeReactionMax(index, -1),
            icon: const Icon(Icons.remove, size: 18),
            color: Colors.orangeAccent,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              compact
                  ? 'R $usedNormal/$maxNormal'
                  : '${t('Reaz', 'React')} $usedNormal/$maxNormal',
              style: const TextStyle(
                color: Colors.orangeAccent,
                fontWeight: FontWeight.w900,
                fontSize: 12,
              ),
            ),
          ),
          IconButton(
            tooltip: t('Aggiungi una reazione', 'Add one reaction'),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 28, height: 32),
            onPressed: () => modificaMasterInitiativeReactionMax(index, 1),
            icon: const Icon(Icons.add, size: 18),
            color: Colors.orangeAccent,
          ),
          PopupMenuButton<String>(
            tooltip: t('Reazioni veloci', 'Fast reactions'),
            color: const Color(0xFF10121A),
            padding: EdgeInsets.zero,
            icon: Icon(
              Icons.bolt,
              size: 18,
              color: maxFast > 0 ? tertiaryColor : Colors.grey,
            ),
            onSelected: (value) {
              if (value == 'fast_minus') {
                modificaMasterInitiativeReactionMax(index, -1, fast: true);
              } else if (value == 'fast_plus') {
                modificaMasterInitiativeReactionMax(index, 1, fast: true);
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                enabled: false,
                child: Text(
                  '${t('Veloci', 'Fast')} $usedFast/$maxFast',
                  style: TextStyle(
                    color: tertiaryColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              PopupMenuItem(
                value: 'fast_minus',
                child: Text(t('-1 veloce', '-1 fast')),
              ),
              PopupMenuItem(
                value: 'fast_plus',
                child: Text(t('+1 veloce', '+1 fast')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> mostraAggiungiSchedaIniziativa() async {
    final localIndexes = masterInitiativeAddableLocalSheetIndexes();
    final importedKeys = schedePersonaggio
        .map((sheet) => '${sheet['realtimeSourceKey'] ?? ''}')
        .where((key) => key.isNotEmpty)
        .toSet();
    final canUseShared = canUseSharedSheetsForMasterInitiative();
    final remoteIndexes = canUseShared
        ? [
            for (int i = 0; i < realtimeSharedSheets.length; i++)
              if (!_requiresOculusIIRules(realtimeSharedSheets[i]['sheet']) &&
                  !importedKeys.contains(
                    '${realtimeSharedSheets[i]['key'] ?? ''}',
                  ))
                i,
          ]
        : <int>[];

    final items = <DropdownMenuItem<String>>[
      for (final index in localIndexes)
        DropdownMenuItem<String>(
          value: 'local:$index',
          child: Text(
            readBoolValue(schedePersonaggio[index]['realtimeSharedSheet'])
                ? '${t('Online', 'Online')} - ${schedePersonaggio[index]['realtimeOwnerName'] ?? '???'} - ${nomeSchedaPersonaggio(index)}'
                : '${index + 1}. ${nomeSchedaPersonaggio(index)}',
            overflow: TextOverflow.ellipsis,
          ),
        ),
      for (final index in remoteIndexes)
        DropdownMenuItem<String>(
          value: 'remote:$index',
          child: Text(
            '${t('Online accesso', 'Online access')} - ${realtimeSharedSheets[index]['ownerName'] ?? '???'} - ${realtimeSharedSheets[index]['sheetName'] ?? '???'}',
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ];

    if (items.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: const Color(0xFF10121A),
          title: Text(
            t('Nessuna scheda aggiungibile', 'No addable sheet'),
            style: TextStyle(color: tertiaryColor, fontWeight: FontWeight.bold),
          ),
          content: Text(
            t(
              'Crea una scheda locale o connettiti come Master/Co-Master per vedere le schede online accessibili.',
              'Create a local sheet or connect as Master/Co-Master to see accessible online sheets.',
            ),
            style: const TextStyle(color: Colors.white),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t('OK', 'OK')),
            ),
          ],
        ),
      );
      return;
    }

    var selected = items.first.value ?? '';
    var rollInitiative = true;
    final result = await showDialog<Map<String, Object>>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setLocalState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF10121A),
              title: Text(
                t('Aggiungi da scheda', 'Add from sheet'),
                style: TextStyle(
                  color: tertiaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: selected,
                      isExpanded: true,
                      dropdownColor: const Color(0xFF11131A),
                      decoration: fieldDecoration(
                        t('Scheda disponibile', 'Available sheet'),
                      ),
                      items: items,
                      onChanged: (value) {
                        if (value == null) return;
                        setLocalState(() => selected = value);
                      },
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile(
                      value: rollInitiative,
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        t('Tira subito iniziativa', 'Roll initiative now'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        t(
                          'Se disattivo, entra con il solo bonus base.',
                          'If off, it enters with base bonus only.',
                        ),
                        style: TextStyle(color: Colors.grey.shade400),
                      ),
                      onChanged: (value) {
                        setLocalState(() => rollInitiative = value);
                      },
                    ),
                    smallInfoText(
                      canUseShared
                          ? t(
                              'Come Master/Co-Master vedi anche le schede online accessibili. Nessun dato nuovo viene inviato online.',
                              'As Master/Co-Master you also see accessible online sheets. No new data is sent online.',
                            )
                          : t(
                              'Vedi solo le tue schede locali.',
                              'You see only your local sheets.',
                            ),
                      color: Colors.grey.shade400,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(t('Annulla', 'Cancel')),
                ),
                ElevatedButton.icon(
                  onPressed: () => Navigator.pop(context, {
                    'value': selected,
                    'roll': rollInitiative,
                  }),
                  icon: const Icon(Icons.group_add),
                  label: Text(t('Aggiungi', 'Add')),
                ),
              ],
            );
          },
        );
      },
    );

    if (result == null) return;
    final value = '${result['value'] ?? ''}';
    final roll = readBoolValue(result['roll'], fallback: true);
    final parts = value.split(':');
    if (parts.length != 2) return;
    final index = int.tryParse(parts[1]);
    if (index == null) return;

    if (parts.first == 'local') {
      addSheetToMasterInitiative(index, rollInitiative: roll);
      return;
    }

    if (parts.first == 'remote') {
      var localIndex = -1;
      setState(() {
        localIndex = ensureRealtimeSharedSheetForInitiative(index);
      });
      if (localIndex >= 0) {
        addSheetToMasterInitiative(localIndex, rollInitiative: roll);
        return;
      }
      setState(() {
        risultato = t(
          'Scheda online non disponibile per la turnistica.',
          'Online sheet not available for initiative.',
        );
        aggiungiLog(risultato);
      });
    }
  }

  Future<void> showInitiativeContextMenu() async {
    if (realtimeService?.isConnected == true &&
        !realtimeIsMasterRole &&
        !realtimeIsCoMasterRole) {
      return;
    }
    final clear = await showModalBottomSheet<bool>(
      context: context,
      builder: (menuContext) => SafeArea(
        child: ListTile(
          leading: const Icon(Icons.clear_all),
          title: const Text('Svuota turnistica'),
          onTap: () => Navigator.pop(menuContext, true),
        ),
      ),
    );
    if (clear == true && mounted) clearMasterInitiativeTokens();
  }

  Widget masterInitiativeTrackerPanel() => GestureDetector(
    onSecondaryTap: showInitiativeContextMenu,
    onLongPress: showInitiativeContextMenu,
    child: buildMasterInitiativeTrackerPanel(),
  );

  Widget buildMasterInitiativeTrackerPanel() {
    if (referenceCampaignStyle && masterInitiativeTokens.isNotEmpty) {
      normalizeMasterInitiativeTokens();
      return Column(
        children: [
          referenceEncounterPanel(
            tokens: masterInitiativeTokens,
            activeIndex: masterInitiativeActiveIndex,
            master: true,
          ),
          dropdownSection(
            borderColor: tertiaryColor,
            title: t('Gestione dello scontro', 'Encounter management'),
            sectionId: 'reference_encounter_management',
            icon: Icons.tune,
            child: masterInitiativeTrackerControls(),
          ),
        ],
      );
    }
    return masterInitiativeTrackerControls();
  }

  Widget masterInitiativeTrackerControls() {
    normalizeMasterInitiativeTokens();
    final compact = lightweightUi;
    final hasTokens = masterInitiativeTokens.isNotEmpty;
    final safeActive = hasTokens
        ? masterInitiativeActiveIndex
              .clamp(0, masterInitiativeTokens.length - 1)
              .toInt()
        : 0;
    final activeToken = hasTokens
        ? masterInitiativeTokens[safeActive]
        : <String, dynamic>{};
    final nextToken = hasTokens
        ? masterInitiativeTokens[(safeActive + 1) %
              masterInitiativeTokens.length]
        : <String, dynamic>{};

    Widget legacyTokenRow(int i) => Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: i == masterInitiativeActiveIndex
            ? tertiaryColor.withValues(alpha: 0.14)
            : Colors.black.withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: i == masterInitiativeActiveIndex
              ? tertiaryColor
              : combatParticipantSideColor(
                  masterInitiativeTokens[i],
                ).withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  '${i + 1}',
                  style: TextStyle(
                    color: tertiaryColor,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Tooltip(
                message:
                    readIntValue(masterInitiativeTokens[i]['colorArgb']) == 0
                    ? masterInitiativeSideEyeLabel(
                        '${masterInitiativeTokens[i]['side'] ?? 'ally'}',
                      )
                    : masterInitiativeSideLabel(
                        '${masterInitiativeTokens[i]['side'] ?? 'ally'}',
                      ),
                child: Icon(
                  Icons.remove_red_eye,
                  color: combatParticipantSideColor(masterInitiativeTokens[i]),
                  size: 18,
                ),
              ),
              const SizedBox(width: 6),
              initiativeTokenAvatar(masterInitiativeTokens[i]),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      oculumNameWithVisibleTitle(
                        '${masterInitiativeTokens[i]['name'] ?? '???'}',
                        '${masterInitiativeTokens[i]['visibleTitleName'] ?? ''}',
                      ),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    knownPowerBadge(
                      publicInitiativeSourceTag(masterInitiativeTokens[i]),
                    ),
                    smallInfoText(
                      '${masterInitiativeSideLabel('${masterInitiativeTokens[i]['side'] ?? 'ally'}')} - ${masterInitiativeTokens[i]['type'] ?? '???'} - Base ${masterInitiativeTokens[i]['initiativeBase'] ?? 0}',
                    ),
                    smallInfoText(
                      '${t('Tiro', 'Roll')} ${masterInitiativeTokens[i]['initiativeRoll'] ?? 0} - ${masterInitiativeStatusLabel('${masterInitiativeTokens[i]['status'] ?? 'ready'}')}',
                      color: masterInitiativeStatusColor(
                        '${masterInitiativeTokens[i]['status'] ?? 'ready'}',
                      ),
                    ),
                    if ('${masterInitiativeTokens[i]['visibleTitleName'] ?? ''}'
                        .trim()
                        .isNotEmpty)
                      smallInfoText(
                        'TITOLO VISIBILE: ${masterInitiativeTokens[i]['visibleTitleName']}\n${masterInitiativeTokens[i]['visibleTitleLegend'] ?? ''}',
                        color: Colors.amberAccent,
                      ),
                    if (oculumCombatTokenHealthLabel(
                      masterInitiativeTokens[i],
                    ).isNotEmpty)
                      smallInfoText(
                        oculumCombatTokenHealthLabel(masterInitiativeTokens[i]),
                        color: Colors.orangeAccent,
                      ),
                  ],
                ),
              ),
              Text(
                '${masterInitiativeTokens[i]['initiativeTotal'] ?? 0}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              masterParticipantMenuButton(
                selectedMasterInitiativeGroupId,
                masterInitiativeTokens[i],
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Tooltip(
              message: t(
                'Vita attuale / massima e Oculum attuale / massimo',
                'Current / maximum HP and current / maximum Oculum',
              ),
              child: Container(
                constraints: const BoxConstraints(minWidth: 48),
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.24),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'HP ${masterInitiativeTokens[i].containsKey('currentHp') ? '${readIntValue(masterInitiativeTokens[i]['currentHp'])}/${readIntValue(masterInitiativeTokens[i]['maxHp'])}' : '—'}',
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'OCU ${masterInitiativeTokens[i].containsKey('currentOculum') ? '${readIntValue(masterInitiativeTokens[i]['currentOculum'])}/${readIntValue(masterInitiativeTokens[i]['maxOculum'])}' : '—'}',
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      style: const TextStyle(
                        color: Colors.lightBlueAccent,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: reportedTurnCard(masterTokenIndex: i, compact: true),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Builder(
                builder: (context) {
                  final token = masterInitiativeTokens[i];
                  final actionUsed = masterInitiativeActionUsed(token);
                  return OutlinedButton.icon(
                    onPressed: masterInitiativeCanToggleAction(i)
                        ? () => toggleMasterInitiativeActionUsed(i)
                        : null,
                    icon: Icon(
                      actionUsed
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      size: 18,
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      foregroundColor: actionUsed
                          ? Colors.greenAccent
                          : primaryColor,
                      side: BorderSide(
                        color: actionUsed ? Colors.greenAccent : primaryColor,
                      ),
                    ),
                    label: Text(
                      compact
                          ? t('Azione', 'Action')
                          : actionUsed
                          ? t('Azione fatta', 'Action used')
                          : t('Azione pronta', 'Action ready'),
                    ),
                  );
                },
              ),
              Builder(
                builder: (context) {
                  final token = masterInitiativeTokens[i];
                  final available = masterInitiativeReactionAvailable(token);
                  final capacity = masterInitiativeReactionCapacity(token);
                  final exhausted = capacity > 0 && available <= 0;
                  return OutlinedButton.icon(
                    onPressed: masterInitiativeCanUseReaction(i)
                        ? () => toggleMasterInitiativeReaction(i)
                        : null,
                    icon: Icon(
                      exhausted ? Icons.replay : Icons.reply,
                      size: 18,
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      foregroundColor: exhausted
                          ? Colors.orangeAccent
                          : tertiaryColor,
                      side: BorderSide(
                        color: exhausted ? Colors.orangeAccent : tertiaryColor,
                      ),
                    ),
                    label: Text(
                      exhausted
                          ? compact
                                ? t('Reaz. OK', 'React OK')
                                : t('Ripristina reazioni', 'Restore reactions')
                          : compact
                          ? 'R $available/$capacity'
                          : '${t('Usa reazione', 'Use reaction')} $available/$capacity',
                    ),
                  );
                },
              ),
              masterInitiativeReactionCounterControl(i, compact: compact),
              masterInitiativeTokenSizeControl(i, compact: compact),
              if (masterInitiativeSheetIndexForToken(
                        masterInitiativeTokens[i],
                      ) >=
                      0 &&
                  monsterLootSourceForSheet(
                        schedePersonaggio[masterInitiativeSheetIndexForToken(
                          masterInitiativeTokens[i],
                        )],
                      ) !=
                      null)
                OutlinedButton.icon(
                  onPressed: () => confirmMonsterKill(i),
                  icon: const Icon(Icons.inventory_2_outlined),
                  label: const Text('Uccisione / Drop'),
                ),
              OutlinedButton.icon(
                onPressed: () => tiraMasterInitiativeTokenQuickRoll(i, 'vc'),
                icon: const Icon(Icons.flash_on, size: 18),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(44, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  foregroundColor: primaryColor,
                  side: BorderSide(color: primaryColor),
                ),
                label: const Text('VC'),
              ),
              OutlinedButton.icon(
                onPressed: () => tiraMasterInitiativeTokenQuickRoll(i, 'cm'),
                icon: const Icon(Icons.shield, size: 18),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(44, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  foregroundColor: tertiaryColor,
                  side: BorderSide(color: tertiaryColor),
                ),
                label: const Text('CM'),
              ),
              if (masterInitiativeTokenIsDowned(masterInitiativeTokens[i]))
                ElevatedButton.icon(
                  onPressed: () => tryRaiseMasterInitiativeCompanion(i),
                  icon: const Icon(Icons.volunteer_activism),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(44, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    backgroundColor: const Color(0xFF7DD3FC),
                    foregroundColor: Colors.black,
                  ),
                  label: Text(
                    compact
                        ? t('Rialza', 'Raise')
                        : t('Rialza compagno', 'Raise companion'),
                  ),
                )
              else ...[
                ElevatedButton.icon(
                  onPressed: () => tiraMasterInitiativeHelp(i),
                  icon: const Icon(Icons.handshake),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(44, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    backgroundColor: const Color(0xFF7EE7C8),
                    foregroundColor: Colors.black,
                  ),
                  label: Text(
                    compact
                        ? t('Aiuta', 'Help')
                        : t('Aiuta compagno', 'Help ally'),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => tiraMasterInitiativeHelp(i, reaction: true),
                  icon: const Icon(Icons.reply, size: 18),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(44, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    foregroundColor: const Color(0xFF7EE7C8),
                    side: const BorderSide(color: Color(0xFF7EE7C8)),
                  ),
                  label: Text(compact ? 'AR' : t('Aiuta R', 'Help R')),
                ),
              ],
              ElevatedButton.icon(
                onPressed: masterInitiativeCanDuplicateAction(i)
                    ? () => duplicateMasterInitiativeActionNow(i)
                    : null,
                icon: const Icon(Icons.control_point_duplicate),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(44, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  backgroundColor: secondaryColor,
                  foregroundColor: primaryColor,
                ),
                label: Text(
                  compact
                      ? t('Duplica', 'Duplicate')
                      : t('Duplica azione', 'Duplicate action'),
                ),
              ),
              if (masterInitiativeTokenIsTemporary(masterInitiativeTokens[i]))
                Chip(
                  avatar: const Icon(Icons.flash_on, size: 16),
                  label: Text(
                    '${t('Azione extra', 'Extra action')} R${masterInitiativeTokens[i]['expiresRound'] ?? masterInitiativeRound}',
                  ),
                  backgroundColor: Colors.orangeAccent.withValues(alpha: 0.18),
                  side: const BorderSide(color: Colors.orangeAccent),
                  labelStyle: const TextStyle(
                    color: Colors.orangeAccent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              if (masterInitiativeReactionUsedThisRound(
                masterInitiativeTokens[i],
              ))
                Builder(
                  builder: (context) {
                    final token = masterInitiativeTokens[i];
                    final used = masterInitiativeReactionUsedTotal(token);
                    final capacity = masterInitiativeReactionCapacity(token);
                    return Chip(
                      avatar: const Icon(Icons.reply, size: 16),
                      label: Text(
                        '${t('Reazioni usate', 'Reactions used')} $used/$capacity',
                      ),
                      backgroundColor: tertiaryColor.withValues(alpha: 0.14),
                      side: BorderSide(color: tertiaryColor),
                      labelStyle: TextStyle(
                        color: tertiaryColor,
                        fontWeight: FontWeight.bold,
                      ),
                    );
                  },
                ),
            ],
          ),
          if (compact &&
              '${masterInitiativeTokens[i]['notes'] ?? ''}'
                  .trim()
                  .isNotEmpty) ...[
            const SizedBox(height: 5),
            smallInfoText(
              '${masterInitiativeTokens[i]['notes'] ?? ''}',
              color: Colors.grey.shade400,
            ),
          ],
          if (!compact) ...[
            const SizedBox(height: 8),
            campoModello(
              fieldKey: ValueKey(
                'master_init_note_${masterInitiativeTokens[i]['id'] ?? i}',
              ),
              label: t('Note', 'Notes'),
              initialValue: '${masterInitiativeTokens[i]['notes'] ?? ''}',
              onChanged: (value) {
                masterInitiativeTokens[i]['notes'] = value;
              },
              maxLines: 2,
            ),
          ],
        ],
      ),
    );

    Widget tokenRow(int i) => masterParticipantContextArea(
      encounterId: selectedMasterInitiativeGroupId,
      token: masterInitiativeTokens[i],
      child: legacyTokenRow(i),
    );

    return gothicPanel(
      borderColor: tertiaryColor,
      padding: EdgeInsets.all(compact ? 10 : 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: turnResetGesture(
                  Text(
                    '${t('Iniziativa Master', 'Master Initiative')} - ${t('Round', 'Round')} $masterInitiativeRound',
                    style: TextStyle(
                      color: tertiaryColor,
                      fontSize: compact ? 17 : 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              if (masterInitiativeTokens.isNotEmpty)
                IconButton(
                  tooltip: t(
                    'Imposta round e turno attivo',
                    'Set round and active turn',
                  ),
                  onPressed: showMasterInitiativeTurnEditor,
                  icon: Icon(Icons.edit_calendar, color: tertiaryColor),
                ),
              Chip(
                label: Text(
                  masterInitiativePublished
                      ? t('Live player', 'Player live')
                      : masterInitiativeManualOrder
                      ? t('Manuale', 'Manual')
                      : t('Auto', 'Auto'),
                ),
                backgroundColor: tertiaryColor.withValues(alpha: 0.16),
                side: BorderSide(color: tertiaryColor),
                labelStyle: TextStyle(
                  color: tertiaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final group in masterInitiativeGroups)
                ChoiceChip(
                  selected:
                      '${group['id'] ?? ''}' == selectedMasterInitiativeGroupId,
                  label: Text(
                    '${group['name'] ?? t('Scontro', 'Encounter')} · R${readIntValue(group['round'], fallback: 1)}',
                  ),
                  onSelected: (_) =>
                      selectMasterInitiativeGroup('${group['id'] ?? ''}'),
                ),
              ActionChip(
                avatar: const Icon(Icons.add, size: 18),
                label: Text(t('Nuovo scontro', 'New encounter')),
                onPressed: addMasterInitiativeGroup,
              ),
              if (masterInitiativeGroups.isNotEmpty)
                ActionChip(
                  avatar: const Icon(Icons.delete_outline, size: 18),
                  label: Text(t('Elimina scontro', 'Delete encounter')),
                  onPressed: () => removeMasterInitiativeGroup(
                    selectedMasterInitiativeGroupId,
                  ),
                ),
            ],
          ),
          SizedBox(height: compact ? 8 : 10),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(compact ? 9 : 12),
            decoration: BoxDecoration(
              color: tertiaryColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: tertiaryColor.withValues(alpha: 0.55)),
            ),
            child: Row(
              children: [
                Icon(Icons.play_circle, color: tertiaryColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasTokens
                            ? '${t('Turno attivo', 'Active turn')}: ${activeToken['name'] ?? '???'}'
                            : t('Nessun turno attivo', 'No active turn'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: compact ? 14 : 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if (hasTokens)
                        Text(
                          '${t('Turno seguente', 'Next turn')}: ${nextToken['name'] ?? '???'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tertiaryColor,
                            fontSize: compact ? 11 : 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                    ],
                  ),
                ),
                if (hasTokens)
                  Text(
                    '${activeToken['initiativeTotal'] ?? 0}',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: compact ? 22 : 28,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          masterAllBattlesTurnDashboard(),
          if (!compact) ...[
            const SizedBox(height: 8),
            smallInfoText(
              t(
                'Tracker da fight: player, NPC, neutrali, mostri, boss e summon. Pubblica ai player per far vedere l ordine finche lo chiudi o invii un aggiornamento.',
                'Fight tracker: players, NPCs, neutrals, monsters, bosses and summons. Publish to players to show the order until you close it or send an update.',
              ),
            ),
          ],
          SizedBox(height: compact ? 8 : 10),
          Wrap(
            spacing: compact ? 6 : 8,
            runSpacing: compact ? 6 : 8,
            children: [
              ElevatedButton.icon(
                onPressed: () =>
                    encounterFightStarted(selectedMasterInitiativeGroupId)
                    ? finishEncounter(selectedMasterInitiativeGroupId)
                    : startEncounterFight(selectedMasterInitiativeGroupId),
                icon: const Icon(Icons.casino),
                label: Text(
                  encounterFightStarted(selectedMasterInitiativeGroupId)
                      ? _reviewFightLabel(selectedMasterInitiativeGroupId)
                      : t('Inizia fight', 'Start fight'),
                ),
              ),
              ..._firstKillReviewButtons(selectedMasterInitiativeGroupId),
              for (final boss in masterInitiativeTokens.where(
                (token) => token['ventusInitializedFor'] != null,
              ))
                if (canUseFightCreator)
                  OutlinedButton.icon(
                    key: const ValueKey('ventus-fifth-core'),
                    onPressed: canSummonVentusFifthCore(boss)
                        ? () => summonVentusFifthCore(boss)
                        : null,
                    icon: const Icon(Icons.air),
                    label: Text(
                      boss['ventusFifthUsed'] == true
                          ? 'Ventus · Quinto nucleo usato'
                          : 'Ventus · Evoca quinto nucleo',
                    ),
                  ),
              if (swordBreakerLocalPickupAvailable)
                OutlinedButton.icon(
                  onPressed: showSwordBreakerPickup,
                  icon: const Icon(Icons.back_hand_outlined),
                  label: Text(t('Armi a terra', 'Dropped weapons')),
                ),
              if (canManageAllThemes)
                OutlinedButton.icon(
                  onPressed: () => masterDiscoverWeakPoint(),
                  icon: const Icon(Icons.visibility_outlined),
                  label: const Text('Punto debole scoperto'),
                ),
              ElevatedButton.icon(
                onPressed: () => rollMasterInitiativeTokens(npcOnly: true),
                icon: const Icon(Icons.smart_toy),
                label: Text(
                  compact ? 'NPC' : t('Rolla mostri/NPC', 'Roll monsters/NPCs'),
                ),
              ),
              ElevatedButton.icon(
                onPressed: mostraAggiungiSchedaIniziativa,
                icon: const Icon(Icons.group_add),
                label: Text(
                  compact ? t('Scheda', 'Sheet') : t('Da scheda', 'From sheet'),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => nextMasterInitiativeTurn(delta: -1),
                icon: const Icon(Icons.chevron_left),
                label: Text(
                  compact ? t('Prec.', 'Prev.') : t('Precedente', 'Previous'),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => nextMasterInitiativeTurn(),
                icon: const Icon(Icons.chevron_right),
                label: Text(
                  compact ? t('Prox', 'Next') : t('Prossimo', 'Next'),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => resetMasterInitiativeRound(),
                icon: const Icon(Icons.restart_alt),
                label: Text(
                  compact ? 'Reset' : t('Reset round', 'Reset round'),
                ),
              ),
              ElevatedButton.icon(
                onPressed: resetMasterInitiativeActions,
                icon: const Icon(Icons.fact_check),
                label: Text(
                  compact
                      ? t('Azioni', 'Actions')
                      : t('Reset azioni', 'Reset actions'),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => resetMasterInitiativeRound(increment: true),
                icon: const Icon(Icons.update),
                label: Text(compact ? '+Round' : t('Nuovo round', 'New round')),
              ),
              ElevatedButton.icon(
                onPressed: masterInitiativePublished
                    ? closeRealtimeInitiativeSnapshot
                    : publishRealtimeInitiativeSnapshot,
                icon: Icon(
                  masterInitiativePublished
                      ? Icons.visibility_off
                      : Icons.visibility,
                ),
                label: Text(
                  masterInitiativePublished
                      ? t('Chiudi player', 'Close players')
                      : t('Pubblica Fight', 'Publish Fight'),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () {
                  setState(() {
                    masterInitiativeManualOrder = false;
                    sortMasterInitiativeTokens(forceInitiative: true);
                    risultato = t(
                      'Ordine iniziativa automatico ripristinato.',
                      'Automatic initiative order restored.',
                    );
                    aggiungiLog(risultato);
                  });
                  programmaSalvataggio();
                  sendRealtimeInitiativeSnapshotIfPublished();
                },
                icon: const Icon(Icons.sort),
                label: Text(
                  compact ? t('Ordina', 'Sort') : t('Auto ordina', 'Auto sort'),
                ),
              ),
              TextButton.icon(
                onPressed: clearMasterInitiativeTokens,
                icon: const Icon(Icons.clear_all),
                label: Text(t('Svuota turnistica', 'Clear initiative')),
              ),
            ],
          ),
          SizedBox(height: compact ? 8 : 12),
          gothicPanel(
            borderColor: primaryColor.withValues(alpha: 0.75),
            padding: EdgeInsets.zero,
            child: Theme(
              data: Theme.of(
                context,
              ).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                initiallyExpanded: masterInitiativeTokens.isEmpty,
                tilePadding: const EdgeInsets.symmetric(horizontal: 10),
                childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                title: Text(
                  t('Aggiungi partecipante manuale', 'Add manual participant'),
                  style: TextStyle(
                    color: primaryColor,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                leading: Icon(Icons.add, color: primaryColor),
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final narrow = constraints.maxWidth < 680;
                      final nameField = campoTesto(
                        label: t('Nome partecipante', 'Participant name'),
                        controller: masterInitiativeNameController,
                        numero: false,
                      );
                      final typeField = campoTesto(
                        label: t('Tipo', 'Type'),
                        controller: masterInitiativeTypeController,
                        numero: false,
                        helper: t(
                          'Player, NPC, Neutrale, Mostro, Boss, Summon.',
                          'Player, NPC, Neutral, Monster, Boss, Summon.',
                        ),
                      );
                      final bonusField = campoTesto(
                        label: t('Bonus iniziativa', 'Initiative bonus'),
                        controller: masterInitiativeBonusController,
                      );

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          narrow
                              ? Column(
                                  children: [
                                    nameField,
                                    const SizedBox(height: 8),
                                    typeField,
                                    const SizedBox(height: 8),
                                    bonusField,
                                  ],
                                )
                              : Row(
                                  children: [
                                    Expanded(flex: 2, child: nameField),
                                    const SizedBox(width: 8),
                                    Expanded(child: typeField),
                                    const SizedBox(width: 8),
                                    Expanded(child: bonusField),
                                  ],
                                ),
                          const SizedBox(height: 8),
                          campoTesto(
                            label: t('Note turno', 'Turn notes'),
                            controller: masterInitiativeNotesController,
                            numero: false,
                            maxLines: compact ? 1 : 2,
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: ElevatedButton.icon(
                              onPressed: addManualMasterInitiativeToken,
                              icon: const Icon(Icons.add),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: tertiaryColor,
                                foregroundColor:
                                    tertiaryColor.computeLuminance() > 0.45
                                    ? Colors.black
                                    : Colors.white,
                              ),
                              label: Text(t('Aggiungi', 'Add')),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: compact ? 8 : 12),
          if (masterInitiativeTokens.isEmpty)
            smallInfoText(
              t(
                'Nessun partecipante. Aggiungine uno manualmente o tira iniziativa dalle schede del party Master.',
                'No participant. Add one manually or roll initiative from Master party sheets.',
              ),
            ),
          if (masterInitiativeTokens.length <= 6)
            for (var i = 0; i < masterInitiativeTokens.length; i++) tokenRow(i)
          else
            SizedBox(
              height: min(
                720.0,
                max(260.0, MediaQuery.sizeOf(context).height * .65),
              ),
              child: ListView.builder(
                key: sheetScrollKey('master_initiative_participants'),
                primary: false,
                // Retain compatibility with Flutter versions before scrollCacheExtent.
                // ignore: deprecated_member_use
                cacheExtent: 180,
                itemCount: masterInitiativeTokens.length,
                itemBuilder: (context, index) => tokenRow(index),
              ),
            ),
        ],
      ),
    );
  }

  Widget masterDashboardActiveSheetPanel() {
    if (schedePersonaggio.isEmpty) {
      return gothicPanel(
        borderColor: tertiaryColor,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t('Scheda attiva', 'Active sheet'),
              style: TextStyle(
                color: tertiaryColor,
                fontWeight: FontWeight.w900,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 8),
            smallInfoText(
              t(
                'Nessuna scheda disponibile. Crea una scheda rapida per iniziare.',
                'No sheet available. Create a quick sheet to start.',
              ),
            ),
          ],
        ),
      );
    }

    final index = schedaCorrente.clamp(0, schedePersonaggio.length - 1).toInt();
    final inParty = sheetInMasterPartyAt(index);
    final side = sheetSideAt(index);
    final sideColor = side == 'enemy'
        ? Colors.redAccent
        : side == 'neutral'
        ? Colors.orangeAccent
        : Colors.greenAccent;

    Widget statPill(String label, String value, Color color) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.48)),
        ),
        child: Text(
          '$label $value',
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w900,
            fontSize: 11,
          ),
        ),
      );
    }

    return gothicPanel(
      borderColor: sideColor,
      padding: const EdgeInsets.all(12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 420;
          final heading = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t('Scheda attiva', 'Active sheet'),
                style: TextStyle(
                  color: sideColor,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                nomeSchedaPersonaggio(index),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 3),
              smallInfoText(
                '${tipoSchedaPersonaggio(index)} - Tag ${sheetTagAt(index)} - ${masterInitiativeSideLabel(side)}',
                color: sideColor,
              ),
            ],
          );

          final body = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  statPill(
                    'HP',
                    '${sheetIntValueAt(index, 'currentHp')}/${sheetMaxHpForDeathAt(index)}',
                    Colors.redAccent,
                  ),
                  statPill(
                    'RES',
                    '${sheetIntValueAt(index, 'resilienza')}',
                    Colors.greenAccent,
                  ),
                  statPill(
                    'VOL',
                    '${sheetIntValueAt(index, 'volonta')}',
                    Colors.red.shade300,
                  ),
                  statPill(
                    'MAT',
                    '${sheetIntValueAt(index, 'materia')}',
                    Colors.lightBlueAccent,
                  ),
                  statPill(
                    'OCU',
                    '${sheetIntValueAt(index, 'oculum')}',
                    oculumStatFormulaColor,
                  ),
                  statPill(
                    'VC',
                    '+${sheetRollBonusAt(index, 'vc')}',
                    primaryColor,
                  ),
                  statPill(
                    'CM',
                    '+${sheetRollBonusAt(index, 'cm')}',
                    primaryColor,
                  ),
                  statPill(
                    'INI',
                    '+${sheetRollBonusAt(index, 'iniziativa')}',
                    tertiaryColor,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              masterPartyQuickRolls(index),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => apriSchedaDaParty(index),
                    icon: const Icon(Icons.edit),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: secondaryColor,
                      foregroundColor: primaryColor,
                    ),
                    label: Text(t('Modifica scheda', 'Edit sheet')),
                  ),
                  if (side != 'enemy')
                    ElevatedButton.icon(
                      onPressed: () => setSheetSideOverride(index, 'enemy'),
                      icon: const Icon(Icons.flash_on),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent.shade700,
                        foregroundColor: Colors.white,
                      ),
                      label: Text(t('Segna nemico', 'Mark enemy')),
                    ),
                  if (side != 'ally')
                    ElevatedButton.icon(
                      onPressed: () => setSheetSideOverride(index, 'ally'),
                      icon: const Icon(Icons.shield),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.greenAccent.shade700,
                        foregroundColor: Colors.black,
                      ),
                      label: Text(t('Segna alleato', 'Mark ally')),
                    ),
                  ElevatedButton.icon(
                    onPressed: () => cambiaSchedaMasterParty(index, !inParty),
                    icon: Icon(inParty ? Icons.group_remove : Icons.group_add),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: inParty
                          ? Colors.redAccent.shade700
                          : tertiaryColor,
                      foregroundColor: inParty
                          ? Colors.white
                          : tertiaryColor.computeLuminance() > 0.45
                          ? Colors.black
                          : Colors.white,
                    ),
                    label: Text(
                      inParty
                          ? t('Togli dal party', 'Remove from party')
                          : t('Aggiungi al party', 'Add to party'),
                    ),
                  ),
                ],
              ),
            ],
          );

          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: masterPartyAvatar(index, size: 54)),
                const SizedBox(height: 10),
                heading,
                const SizedBox(height: 10),
                body,
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              masterPartyAvatar(index, size: 54),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [heading, const SizedBox(height: 10), body],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget masterDashboardRosterPanel({bool initiallyExpanded = false}) {
    final partyIndexes = masterPartyIndexes();
    // The Master can own hundreds of sheets.  Keep the at-a-glance party
    // useful without making a Wrap instantiate every avatar at once: the full
    // roster remains available below through the virtualized list.
    final partyPreview = partyIndexes.take(24).toList(growable: false);

    return gothicPanel(
      borderColor: const Color(0xFF7EE7C8),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.groups, color: Colors.greenAccent, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t('Party e schede', 'Party and sheets'),
                  style: TextStyle(
                    color: Colors.greenAccent,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                '${partyIndexes.length}/${schedePersonaggio.length}',
                style: TextStyle(
                  color: tertiaryColor,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (partyIndexes.isEmpty)
            smallInfoText(
              t(
                'Nessuna scheda nel party Master.',
                'No sheet in the Master party.',
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 10,
              children: [
                for (final index in partyPreview) masterPartyHexBadge(index),
              ],
            ),
          if (partyPreview.length < partyIndexes.length) ...[
            const SizedBox(height: 6),
            smallInfoText(
              t(
                'Anteprima: ${partyPreview.length} di ${partyIndexes.length}. Tutte le schede restano disponibili nell’elenco qui sotto.',
                'Preview: ${partyPreview.length} of ${partyIndexes.length}. Every sheet remains available in the list below.',
              ),
              color: Colors.white54,
            ),
          ],
          const SizedBox(height: 8),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              initiallyExpanded: initiallyExpanded,
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              iconColor: primaryColor,
              collapsedIconColor: primaryColor,
              title: Text(
                t('Gestisci schede salvate', 'Manage saved sheets'),
                style: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.w900,
                ),
              ),
              children: [
                SizedBox(
                  // A bounded inner viewport makes ListView.builder retain
                  // only the rows around the scroll position, instead of
                  // holding one tile/avatar per saved sheet in memory.
                  height: min(
                    520.0,
                    max(56.0, schedePersonaggio.length * 64.0),
                  ),
                  child: ListView.builder(
                    key: const PageStorageKey<String>(
                      'master_dashboard_saved_sheets',
                    ),
                    itemCount: schedePersonaggio.length,
                    addAutomaticKeepAlives: false,
                    addRepaintBoundaries: true,
                    itemExtent: 64,
                    itemBuilder: (context, i) {
                      return GestureDetector(
                        child: CheckboxListTile(
                          key: ValueKey<String>(
                            'master_roster_${sheetTagAt(i)}',
                          ),
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                          ),
                          value: sheetInMasterPartyAt(i),
                          activeColor: Colors.greenAccent,
                          checkColor: Colors.black,
                          secondary: masterPartyAvatar(i, size: 36),
                          title: Text(
                            nomeSchedaPersonaggio(i),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          subtitle: Text(
                            '${tipoSchedaPersonaggio(i)} - ${sheetTagAt(i)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: tertiaryColor,
                              fontSize: 11,
                            ),
                          ),
                          onChanged: (selected) =>
                              cambiaSchedaMasterParty(i, selected == true),
                          controlAffinity: ListTileControlAffinity.trailing,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget monsterBookEntryPreview(MonsterBookEntry entry, {double size = 48}) {
    final weakMinor = entry.formTags.contains('Creatura Minore');
    final color = entry.isNpc
        ? Colors.greenAccent
        : entry.isBoss
        ? Colors.amberAccent
        : entry.isMiniBoss
        ? Colors.deepOrangeAccent
        : weakMinor
        ? Colors.lightBlueAccent
        : Colors.redAccent;
    final trimmedName = cleanUiText(entry.nameIt).trim();
    final initial = trimmedName.isEmpty ? '?' : trimmedName.characters.first;
    final icon = entry.isNpc
        ? Icons.person_outline
        : entry.isBoss
        ? Icons.workspace_premium_outlined
        : entry.isMiniBoss
        ? Icons.shield_outlined
        : weakMinor
        ? Icons.bug_report_outlined
        : Icons.pest_control_outlined;

    // Sigil for entries without artwork and for text-only dossiers.
    return RepaintBoundary(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: const Color(0xFF090B11),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withValues(alpha: 0.72)),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(icon, color: color.withValues(alpha: 0.68), size: size * 0.5),
            Align(
              alignment: Alignment.bottomRight,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0xFF090B11),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(5),
                  ),
                ),
                child: Text(
                  initial.toUpperCase(),
                  style: TextStyle(
                    color: color,
                    fontSize: max(11, size * 0.24),
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Small approved artwork for creature selectors and the Master catalogue.
  Widget creatureRecognitionPreview(
    MonsterBookEntry entry, {
    double size = 48,
    bool canEnlarge = false,
    bool revealName = true,
  }) {
    final theme = oculumCreatureRecognitionTheme(entry);
    final asset = theme.illustration;
    if (asset == null) return monsterBookEntryPreview(entry, size: size);
    final label = revealName
        ? entry.nameIt
        : t('Creatura non identificata', 'Unidentified creature');
    final preview = ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: size * 1.5,
        height: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              asset,
              key: ValueKey('creature-recognition-${entry.id}'),
              fit: BoxFit.contain,
              cacheWidth: 192,
              semanticLabel: label,
              errorBuilder: (_, _, _) =>
                  monsterBookEntryPreview(entry, size: size),
            ),
            if (theme.monster.id != entry.id)
              const Align(
                alignment: Alignment.bottomCenter,
                child: ColoredBox(
                  color: Color(0xdd090b11),
                  child: Text(
                    'Forma base',
                    style: TextStyle(fontSize: 9, color: Colors.white),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (!canEnlarge) return preview;
    final enlarge = t('Ingrandisci immagine', 'Enlarge image');
    return Tooltip(
      message: '$enlarge · $label',
      child: InkWell(
        key: ValueKey('enlarge-creature-${entry.id}'),
        borderRadius: BorderRadius.circular(6),
        onTap: () => showCreatureArtwork(
          asset: asset,
          label: label,
          base: theme.monster.id != entry.id,
        ),
        child: preview,
      ),
    );
  }

  Future<void> showCreatureArtwork({
    required String asset,
    required String label,
    required bool base,
  }) async {
    await oculumShowDialogUntilClosed<void>(
      context: context,
      builder: (dialogContext) {
        final size = MediaQuery.sizeOf(dialogContext);
        return AlertDialog(
          key: const ValueKey('enlarged-creature-artwork'),
          title: Text(
            base ? '$label · ${t('Forma base', 'Base form')}' : label,
          ),
          content: SizedBox(
            width: min(1024.0, max(80.0, size.width - 72)),
            height: min(660.0, size.height * .65),
            child: _OculumZoomableImage(
              child: Image.asset(
                asset,
                fit: BoxFit.contain,
                semanticLabel: label,
                errorBuilder: (_, _, _) => Center(
                  child: Text(
                    t('Immagine non disponibile', 'Image unavailable'),
                  ),
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(t('Chiudi', 'Close')),
            ),
          ],
        );
      },
    );
  }

  List<String> parseMonsterBookList(String raw) {
    return raw
        .split(RegExp(r'[\n,;]+'))
        .map((value) => cleanUiText(value).trim())
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList(growable: false);
  }

  Future<void> showMonsterBookEditor([MonsterBookEntry? existing]) async {
    final rulesController = TextEditingController(
      text: const JsonEncoder.withIndent(
        '  ',
      ).convert(existing?.encounterRules ?? {}),
    );
    final coreStatControllers = <String, TextEditingController>{
      for (final key in _monsterBookCoreStatKeys)
        key: TextEditingController(text: existing?.stats[key]?.toString()),
    };
    final editedHabitats = <String>{...?existing?.planeIds};
    final nameItController = TextEditingController(text: existing?.nameIt);
    final nameEnController = TextEditingController(text: existing?.nameEn);
    final descriptionController = TextEditingController(text: existing?.descIt);
    final formsController = TextEditingController(
      text: existing?.formTags.join(', '),
    );
    final descriptionEnController = TextEditingController(
      text: existing?.descEn,
    );
    final weakPointController = TextEditingController(
      text: existing?.weakPointDescriptionIt ?? '',
    );
    final weakPointEnController = TextEditingController(
      text: existing?.weakPointDescriptionEn ?? '',
    );
    final originalResistances =
        existing?.damageResistancePresets ?? const <String, String>{};
    final originalResistanceText = originalResistances.entries
        .map((entry) => '${entry.key}=${entry.value}')
        .join('\n');
    final damageResistanceController = TextEditingController(
      text: originalResistanceText,
    );
    final elementController = TextEditingController(
      text: existing?.elementId ?? 'fisico',
    );
    final dropsController = TextEditingController(
      text: existing?.dropIds.join(', '),
    );
    final skillsController = TextEditingController(
      text: existing?.skillIds.join(', '),
    );
    final weaponsController = TextEditingController(
      text: existing?.weaponTags.join(', '),
    );
    final armorController = TextEditingController(
      text: existing?.armorTags.join(', '),
    );
    final hpController = TextEditingController(
      text: existing?.stats['hp']?.toString(),
    );
    final attackController = TextEditingController(
      text: existing?.stats['atk']?.toString(),
    );
    final defenseController = TextEditingController(
      text: existing?.stats['def']?.toString(),
    );
    final speedController = TextEditingController(
      text: existing?.stats['spd']?.toString(),
    );
    var previewImageBase64 = existing?.imageBase64 ?? '';
    var presetType = existing?.presetType ?? 'Mostro';
    var canWieldWeapons = existing?.canWieldWeapons ?? false;
    var nullFateless = existing?.isNullFateless ?? false;

    InputDecoration decoration(String label) {
      return InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: tertiaryColor),
        filled: true,
        fillColor: const Color(0xFF0C0E15),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: primaryColor.withValues(alpha: 0.35)),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(color: primaryColor),
        ),
      );
    }

    final result = await oculumShowDialogUntilClosed<MonsterBookEntry>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          Widget preview() {
            final draft = (existing ?? defaultMonsterBookEntries.first)
                .copyWith(
                  nameIt: nameItController.text,
                  imageBase64: previewImageBase64,
                  isNpc: presetType == 'NPC',
                );
            final imageBytes = decodedBase64ImageCached(previewImageBase64);
            if (imageBytes != null && imageBytes.isNotEmpty) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.memory(
                  imageBytes,
                  width: 76,
                  height: 76,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, _, _) =>
                      monsterBookEntryPreview(draft, size: 76),
                ),
              );
            }
            return monsterBookEntryPreview(draft, size: 76);
          }

          return AlertDialog(
            backgroundColor: backgroundMidColor,
            title: Text(
              existing == null
                  ? t('Aggiungi preset', 'Add preset')
                  : t('Modifica preset', 'Edit preset'),
              style: TextStyle(color: primaryColor),
            ),
            content: SizedBox(
              width: min(MediaQuery.of(dialogContext).size.width * 0.92, 720),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        preview(),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            children: [
                              DropdownButtonFormField<String>(
                                initialValue: presetType,
                                dropdownColor: backgroundMidColor,
                                decoration: decoration(
                                  t('Categoria', 'Category'),
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'Mostro',
                                    child: Text('Mostro'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Mostro Mini Boss',
                                    child: Text('Mostro Mini Boss'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Mostro Boss',
                                    child: Text('Mostro Boss'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'NPC',
                                    child: Text('NPC'),
                                  ),
                                ],
                                onChanged: (value) {
                                  if (value == null) return;
                                  setDialogState(() => presetType = value);
                                },
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final bytes =
                                      await readMapTokenImageFromClipboard();
                                  if (!mounted) return;
                                  if (bytes == null || bytes.isEmpty) {
                                    setState(() {
                                      risultato = t(
                                        'Copia un immagine negli appunti, poi riprova.',
                                        'Copy an image to the clipboard, then try again.',
                                      );
                                      aggiungiLog(risultato);
                                    });
                                    return;
                                  }
                                  setDialogState(() {
                                    previewImageBase64 = base64Encode(bytes);
                                  });
                                },
                                icon: const Icon(Icons.image_outlined),
                                label: Text(
                                  t('Incolla immagine', 'Paste image'),
                                ),
                              ),
                              if (previewImageBase64.trim().isNotEmpty)
                                TextButton.icon(
                                  onPressed: () => setDialogState(
                                    () => previewImageBase64 = '',
                                  ),
                                  icon: const Icon(Icons.hide_image_outlined),
                                  label: Text(
                                    t('Rimuovi immagine', 'Remove image'),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: nameItController,
                      decoration: decoration(t('Nome', 'Name')),
                      onChanged: (_) => setDialogState(() {}),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: nameEnController,
                      decoration: decoration(t('Nome inglese', 'English name')),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: descriptionController,
                      maxLines: 3,
                      decoration: decoration(t('Descrizione', 'Description')),
                    ),
                    TextField(
                      controller: formsController,
                      decoration: decoration(
                        'Forme ed etichette (separate da virgole)',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: descriptionEnController,
                      maxLines: 2,
                      decoration: decoration(
                        t('Descrizione inglese', 'English description'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final entry in coreStatControllers.entries)
                          SizedBox(
                            width: 120,
                            child: TextField(
                              controller: entry.value,
                              keyboardType: TextInputType.number,
                              decoration: decoration(entry.key),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ExpansionTile(
                      title: const Text('Regole speciali modificabili (JSON)'),
                      children: [
                        TextField(
                          controller: rulesController,
                          minLines: 3,
                          maxLines: 12,
                          decoration: decoration(
                            'Costi, soglie, premi e proprietà speciali',
                          ),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final habitat in oculumMonsterHabitats.entries)
                          FilterChip(
                            label: Text(habitat.value),
                            selected: editedHabitats.contains(habitat.key),
                            onSelected: (selected) => setDialogState(() {
                              if (selected) {
                                editedHabitats.add(habitat.key);
                              } else {
                                editedHabitats.remove(habitat.key);
                              }
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: weakPointController,
                      maxLines: 2,
                      decoration: decoration(
                        'Punto debole anatomico (italiano)',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: weakPointEnController,
                      maxLines: 2,
                      decoration: decoration('Weak point anatomy (English)'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: damageResistanceController,
                      maxLines: 4,
                      decoration:
                          decoration(
                            t(
                              'Resistenze personalizzate',
                              'Custom resistances',
                            ),
                          ).copyWith(
                            hintText: 'taglio=Resistenza Leggera',
                            helperText: t(
                              'Una per riga. Gli altri tipi seguono l’anatomia e l’elemento del mostro.',
                              'One per line. Other types follow the creature’s anatomy and element.',
                            ),
                            helperMaxLines: 2,
                          ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: elementController,
                      decoration: decoration(t('Elemento', 'Element')),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: dropsController,
                      maxLines: 2,
                      decoration: decoration(
                        t(
                          'Drop inventario, separati da virgola',
                          'Inventory drops, comma separated',
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: skillsController,
                      maxLines: 2,
                      decoration: decoration(
                        t(
                          'Skill, separate da virgola',
                          'Skills, comma separated',
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final fields = [
                          TextField(
                            controller: hpController,
                            keyboardType: TextInputType.number,
                            decoration: decoration('HP'),
                          ),
                          TextField(
                            controller: attackController,
                            keyboardType: TextInputType.number,
                            decoration: decoration('ATK'),
                          ),
                          TextField(
                            controller: defenseController,
                            keyboardType: TextInputType.number,
                            decoration: decoration('DEF'),
                          ),
                          TextField(
                            controller: speedController,
                            keyboardType: TextInputType.number,
                            decoration: decoration('SPD'),
                          ),
                        ];
                        if (constraints.maxWidth < 520) {
                          return Column(
                            children: [
                              for (final field in fields) ...[
                                field,
                                const SizedBox(height: 8),
                              ],
                            ],
                          );
                        }
                        return Row(
                          children: [
                            for (var i = 0; i < fields.length; i++) ...[
                              Expanded(child: fields[i]),
                              if (i != fields.length - 1)
                                const SizedBox(width: 8),
                            ],
                          ],
                        );
                      },
                    ),
                    TextField(
                      controller: weaponsController,
                      decoration: decoration(t('Tag armi', 'Weapon tags')),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: armorController,
                      decoration: decoration(t('Tag armature', 'Armor tags')),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: canWieldWeapons,
                      title: Text(
                        t('Puo usare armi', 'Can wield weapons'),
                        style: const TextStyle(color: Colors.white),
                      ),
                      onChanged: (value) =>
                          setDialogState(() => canWieldWeapons = value),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: nullFateless,
                      title: const Text(
                        'Null / Fateless',
                        style: TextStyle(color: Colors.white),
                      ),
                      onChanged: (value) =>
                          setDialogState(() => nullFateless = value),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(t('Annulla', 'Cancel')),
              ),
              ElevatedButton.icon(
                onPressed: () {
                  final nameIt = cleanUiText(nameItController.text).trim();
                  if (nameIt.isEmpty) return;
                  Map<String, dynamic> editedRules;
                  try {
                    editedRules = Map<String, dynamic>.from(
                      jsonDecode(rulesController.text) as Map,
                    );
                  } catch (_) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Regole JSON non valide: correggile prima di salvare.',
                        ),
                      ),
                    );
                    return;
                  }
                  final id =
                      existing?.id ??
                      newMonsterBookEntryId(nameItController.text);
                  final isMiniBoss = presetType == 'Mostro Mini Boss';
                  final isBoss = presetType == 'Mostro Boss';
                  final isNpc = presetType == 'NPC';
                  Navigator.of(dialogContext).pop(
                    MonsterBookEntry(
                      id: id,
                      nameIt: nameIt,
                      nameEn: cleanUiText(nameEnController.text).trim().isEmpty
                          ? nameIt
                          : cleanUiText(nameEnController.text).trim(),
                      descIt: cleanUiText(descriptionController.text).trim(),
                      descEn:
                          cleanUiText(
                            descriptionEnController.text,
                          ).trim().isEmpty
                          ? cleanUiText(descriptionController.text).trim()
                          : cleanUiText(descriptionEnController.text).trim(),
                      elementId:
                          cleanUiText(elementController.text).trim().isEmpty
                          ? 'fisico'
                          : cleanUiText(elementController.text).trim(),
                      // Le immagini sono opzionali e personali: i preset di
                      // default non ne assegnano mai una automaticamente.
                      spriteAssetPath: existing?.spriteAssetPath ?? '',
                      imageBase64: previewImageBase64,
                      isMiniBoss: isMiniBoss,
                      isBoss: isBoss,
                      isNpc: isNpc,
                      isNullFateless: nullFateless,
                      planeIds: editedHabitats.toList(),
                      encounterRules: editedRules,
                      weakPointIt: cleanUiText(weakPointController.text).trim(),
                      weakPointEn: cleanUiText(
                        weakPointEnController.text,
                      ).trim(),
                      damageResistancePresets: _editedMonsterResistances(
                        damageResistanceController.text,
                        originalResistanceText,
                        originalResistances,
                      ),
                      stats: oculumMonsterBookEditedStats(
                        existing?.stats ?? const {},
                        {
                          for (final entry in coreStatControllers.entries)
                            entry.key: entry.value.text,
                          'hp': hpController.text,
                          'atk': attackController.text,
                          'def': defenseController.text,
                          'spd': speedController.text,
                        },
                      ),
                      skillIds: parseMonsterBookList(skillsController.text),
                      dropIds: parseMonsterBookList(dropsController.text),
                      dropChances: existing?.dropChances ?? const {},
                      inventoryItems: existing?.inventoryItems ?? const [],
                      canWieldWeapons: canWieldWeapons,
                      weaponTags: parseMonsterBookList(weaponsController.text),
                      armorTags: parseMonsterBookList(armorController.text),
                      classificationTags: parseMonsterBookList(
                        formsController.text,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.save),
                label: Text(t('Salva', 'Save')),
              ),
            ],
          );
        },
      ),
    );

    for (final controller in [
      rulesController,
      ...coreStatControllers.values,
      nameItController,
      nameEnController,
      descriptionController,
      formsController,
      descriptionEnController,
      weakPointController,
      weakPointEnController,
      damageResistanceController,
      elementController,
      dropsController,
      skillsController,
      weaponsController,
      armorController,
      hpController,
      attackController,
      defenseController,
      speedController,
    ]) {
      controller.dispose();
    }
    if (mounted && result != null) {
      await upsertMonsterBookEntry(result);
    }
  }

  String monsterBookQuickStatsLabel(MonsterBookEntry entry) {
    final stats = entry.stats;
    final phases = (stats['combatPhases'] ?? 1) > 1
        ? ' • ${entry.presetType} • ${stats['combatPhases']} fasi'
        : '';
    if (stats.containsKey('resilienza') || stats.containsKey('defense')) {
      return 'Lv ${stats['level'] ?? 0} • RES ${stats['resilienza'] ?? 3} • VOL ${stats['volonta'] ?? 1} • MAT ${stats['materia'] ?? 0} • OCU ${stats['oculum'] ?? 1} • DIF ${stats['defense'] ?? stats['def'] ?? 0}${(stats['shield'] ?? 0) > 0 ? ' • SCU ${stats['shield']}' : ''}$phases';
    }
    return 'HP ${stats['hp'] ?? 0} • ATK ${stats['atk'] ?? 0} • DIF ${stats['def'] ?? 0}';
  }

  Future<void> showMonsterBookQuickSpawnDialog(
    MonsterBookEntry entry, {
    bool forFightCreator = false,
    int? initialLevel,
  }) async {
    if (forFightCreator && !canUseFightCreator) return;
    final creatorScope = forFightCreator ? permissionScope : null;
    final level = TextEditingController(
      text: '${initialLevel ?? entry.stats['level'] ?? 1}',
    );
    final quantity = forFightCreator ? TextEditingController(text: '1') : null;
    final initial = oculumMonsterCreationStats(
      entry,
      max(0, int.tryParse(level.text) ?? 0),
    );
    final controllers = {
      for (final key in initial.keys)
        key: TextEditingController(text: '${initial[key]}'),
    };
    var variant = 'base';
    var generating = false;
    void distribute() {
      final allocated = oculumMonsterCreationStats(
        entry,
        max(0, int.tryParse(level.text) ?? 0),
      );
      for (final key in controllers.keys) {
        controllers[key]!.text = '${allocated[key]}';
      }
    }

    try {
      await oculumShowDialogUntilClosed<void>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, refresh) {
            final selectedLevel = max(0, int.tryParse(level.text) ?? 0);
            final selectedGrade = oculumGradeForLevel(selectedLevel);
            final hasOculumArt = oculumMonsterHasOculumArt(entry);
            final expected = oculumMonsterCreationStats(
              entry,
              selectedLevel,
            ).values.fold<int>(0, (a, b) => a + b);
            final assigned = controllers.values.fold<int>(
              0,
              (a, c) => a + max(0, int.tryParse(c.text) ?? 0),
            );
            final ocu = max(0, int.tryParse(controllers['oculum']!.text) ?? 0);
            final validOculum = hasOculumArt
                ? ocu >= (entry.stats['oculum'] ?? 0)
                : ocu == 0;
            final validNumbers = controllers.values.every(
              (c) => int.tryParse(c.text) != null && int.parse(c.text) >= 0,
            );
            final madnessBlocked =
                !haPermessiMaster &&
                isFolliaGhostText(
                  '${systemMonsterGeneratorDescription(entry)} ${entry.nameIt}',
                ) &&
                !folliaGeneratoreSbloccato();
            final count = quantity == null ? 1 : int.tryParse(quantity.text);
            final validCount = count != null && count >= 1 && count <= 10;
            final valid = validNumbers && assigned == expected && validOculum;
            if (forFightCreator && !canUseFightCreator) {
              return const SizedBox.shrink();
            }
            return AlertDialog(
              backgroundColor: backgroundMidColor,
              title: Text('Genera ${entry.nameIt}'),
              content: SizedBox(
                width: 460,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (quantity != null)
                        TextField(
                          key: const ValueKey('fight-creator-creature-count'),
                          controller: quantity,
                          enabled: !generating,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: t(
                              'Numero di creature',
                              'Number of creatures',
                            ),
                            helperText: t(
                              'Una scheda per creatura (1–10)',
                              'One sheet per creature (1–10)',
                            ),
                            errorText: validCount
                                ? null
                                : t('Inserisci da 1 a 10', 'Enter 1 to 10'),
                          ),
                          onChanged: (_) => refresh(() {}),
                        ),
                      TextField(
                        controller: level,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Livello'),
                        onChanged: (_) => refresh(distribute),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Grado $selectedGrade · +${oculumMonsterStatPointsPerGrade(entry.creationStatType)} punti per Grado',
                      ),
                      if (forFightCreator)
                        Text(
                          'Potenza base: ${oculumScoutPower(selectedLevel, controllers.values.map((c) => max(0, int.tryParse(c.text) ?? 0)), grade: selectedGrade)} · il riepilogo leggerà i totali effettivi della scheda creata.',
                          key: const ValueKey('fight-creator-spawn-power'),
                        ),
                      if (forFightCreator)
                        smallInfoText(
                          t(
                            'Ogni nuovo nemico ha il 20% di probabilità di nascere ferito, con il 25–75% della Vita massima. Un solo sorteggio per creatura; la Vita resta modificabile dalla scheda.',
                            'Each new enemy has a 20% chance to start wounded, with 25–75% of maximum Life. Rolled once per creature; Life remains editable on its sheet.',
                          ),
                        ),
                      const SizedBox(height: 8),
                      smallInfoText(
                        hasOculumArt
                            ? 'L’assegnazione automatica legge categoria, nome, descrizione e tecniche, poi distribuisce i punti di livello e grado rispettando i punti forti e colmando le statistiche più carenti. Puoi sempre correggere ogni valore.'
                            : 'L’assegnazione automatica legge la creatura e distribuisce i punti di livello e grado fra Resilienza, Volontà e Materia, senza assegnare Oculum in assenza di un Art. Puoi sempre correggere ogni valore.',
                      ),
                      if (selectedLevel == 0)
                        smallInfoText(
                          'Livello 0: redistribuisce il totale della base del Book, senza bonus di Grado.',
                        ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: variant,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Variante',
                        ),
                        items: const [
                          DropdownMenuItem(value: 'base', child: Text('Base')),
                          DropdownMenuItem(
                            value: 'predatore',
                            child: Text('Predatore · assalto e inseguimento'),
                          ),
                          DropdownMenuItem(
                            value: 'elite',
                            child: Text(
                              'Élite · poteri e statistiche superiori',
                            ),
                          ),
                        ],
                        onChanged: (value) =>
                            refresh(() => variant = value ?? 'base'),
                      ),
                      for (final key in controllers.keys)
                        TextField(
                          controller: controllers[key],
                          keyboardType: TextInputType.number,
                          onChanged: (_) => refresh(() {}),
                          decoration: InputDecoration(
                            labelText: switch (key) {
                              'resilienza' => 'Resilienza',
                              'volonta' => 'Volontà',
                              'materia' => 'Materia',
                              _ => 'Oculum',
                            },
                          ),
                        ),
                      const SizedBox(height: 10),
                      if (madnessBlocked)
                        smallInfoText(
                          'Serve almeno 1 Follia nel party. Master e co-Master possono oltrepassare questo requisito.',
                        ),
                      Text(
                        'Punti assegnati: $assigned / $expected',
                        style: TextStyle(
                          color: valid
                              ? Colors.greenAccent
                              : Colors.amberAccent,
                        ),
                      ),
                      if (!validOculum)
                        Text(
                          hasOculumArt
                              ? 'L’Oculum assegnato non può essere inferiore al valore base del Monster Book.'
                              : 'Senza Oculum Art, Oculum deve restare a zero.',
                        ),
                      TextButton.icon(
                        onPressed: () => refresh(distribute),
                        icon: const Icon(Icons.balance),
                        label: const Text(
                          'Assegna automaticamente in base alla build',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: generating
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Annulla'),
                ),
                FilledButton(
                  onPressed:
                      generating || !valid || !validCount || madnessBlocked
                      ? null
                      : () async {
                          if (generating) return;
                          if (forFightCreator &&
                              (!canUseFightCreator ||
                                  creatorScope != permissionScope)) {
                            return;
                          }
                          quickSheetNameController.text = entry.nameIt;
                          quickSheetDescriptionController.text =
                              systemMonsterGeneratorDescription(entry);
                          refresh(() => generating = true);
                          quickSheetCountController.text = '$count';
                          await creaSchedaRapidaMaster(
                            forcedType: entry.presetType,
                            fallbackName: entry.nameIt,
                            sideOverride: entry.generationSide,
                            forceEnemyProfile: entry.generationSide == 'enemy',
                            livelloForzato: selectedLevel,
                            statsMostroForzate: {
                              for (final key in controllers.keys)
                                key: int.parse(controllers[key]!.text),
                            },
                            monsterVariant: variant,
                            monsterBookSource: entry,
                            fightCreatorScope: creatorScope,
                          );
                          if (dialogContext.mounted) {
                            Navigator.pop(dialogContext);
                          }
                        },
                  child: Text(
                    forFightCreator
                        ? count == null || count <= 1
                              ? 'Crea scheda'
                              : 'Crea $count schede'
                        : 'Genera nella mia scheda',
                  ),
                ),
              ],
            );
          },
        ),
      );
    } finally {
      level.dispose();
      quantity?.dispose();
      for (final controller in controllers.values) {
        controller.dispose();
      }
    }
  }

  Widget monsterHabitatFilter(String value, ValueChanged<String> changed) {
    final family = value == 'kind:realms'
        ? 'realms'
        : value == 'kind:microrealities' ||
              oculumMicroRealityIds.contains(value)
        ? 'microrealities'
        : value.isNotEmpty
        ? 'realms'
        : '';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey('monster-location-family-$family'),
          initialValue: family,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Ambientazione',
            prefixIcon: Icon(Icons.public),
          ),
          items: const [
            DropdownMenuItem(value: '', child: Text('Regni e microrealtà')),
            DropdownMenuItem(value: 'realms', child: Text('Solo regni')),
            DropdownMenuItem(
              value: 'microrealities',
              child: Text('Solo microrealtà'),
            ),
          ],
          onChanged: (next) {
            if (next != null) changed(next.isEmpty ? '' : 'kind:$next');
          },
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          key: ValueKey('monster-habitat-$value'),
          initialValue: oculumMonsterHabitats.containsKey(value) ? value : '',
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Luogo',
            prefixIcon: Icon(Icons.place_outlined),
          ),
          items: [
            const DropdownMenuItem(
              value: '',
              child: Text('Tutti i luoghi del gruppo'),
            ),
            for (final habitat in oculumMonsterHabitats.entries)
              if (family.isEmpty ||
                  (family == 'microrealities') ==
                      oculumMicroRealityIds.contains(habitat.key))
                DropdownMenuItem(
                  value: habitat.key,
                  child: Text(habitat.value),
                ),
          ],
          onChanged: (next) {
            if (next != null) {
              changed(
                next.isEmpty && family.isNotEmpty ? 'kind:$family' : next,
              );
            }
          },
        ),
      ],
    );
  }

  Widget masterDashboardMonsterBookPanel() {
    if (!haPermessiMaster) return const SizedBox.shrink();
    final query = oculumNormalizeText(monsterBookSearchController.text);
    final manualEntries = monsterBookEntries.where(
      (entry) => entry.visibleInMonsterBook,
    );
    String categoryFor(MonsterBookEntry entry) {
      if (entry.isBoss) return 'Boss';
      if (entry.isMiniBoss) return 'Mini Boss';
      if (entry.formTags.contains('Creatura Minore')) return 'Creature Minori';
      return 'Mostro';
    }

    String tierFor(MonsterBookEntry entry) {
      if (entry.isBoss) return 'Boss';
      if (entry.isMiniBoss) return 'Mini Boss';
      final total = [
        'resilienza',
        'volonta',
        'materia',
        'oculum',
      ].fold<int>(0, (sum, key) => sum + (entry.stats[key] ?? 0));
      if (total <= 8) return 'Facili';
      if (total <= 18) return 'Medi';
      return 'Difficili';
    }

    // Il Book può contenere centinaia di mostri e varianti: la scansione è
    // riusata finché non cambiano query, filtro o la lista configurata.
    final nameQuery = OculumNameQuery(query);
    final preferredElements = sheetElementsForNameSearch(query);
    final elementOrderKey = (preferredElements.toList()..sort()).join(',');
    final nameRanks = <String, int>{};
    final filterCacheKey =
        'power-asc|${identityHashCode(monsterBookEntries)}|$query|$elementOrderKey|$monsterBookTierFilter|$monsterBookHabitatFilter|$monsterBookKnowledgeFilter|$monsterBookFinishedOnly|${combatKnowledgeRevision.value}';
    final filtered = monsterBookFilterCacheKey == filterCacheKey
        ? monsterBookFilterCache
        : manualEntries
              .where((entry) {
                if (monsterBookFinishedOnly &&
                    OculumMonsterTheme.desktopIllustrationForId(entry.id) ==
                        null) {
                  return false;
                }
                final known = monsterBookPartyKnowsAny(entry.id);
                if (monsterBookKnowledgeFilter == 'known' && !known ||
                    monsterBookKnowledgeFilter == 'locked' && known) {
                  return false;
                }
                final categoryMatches =
                    monsterBookTierFilter == 'Tutti' ||
                    categoryFor(entry) == monsterBookTierFilter ||
                    entry.formTags.contains(monsterBookTierFilter) ||
                    tierFor(entry) == monsterBookTierFilter;
                if (!categoryMatches ||
                    !oculumMonsterMatchesHabitatFilter(
                      entry,
                      monsterBookHabitatFilter,
                    )) {
                  return false;
                }
                if (query.isEmpty) return true;
                final nameScore = oculumMonsterNameMatchScore(
                  entry,
                  nameQuery,
                  normalize: oculumNormalizeText,
                );
                if (nameScore > 0) {
                  nameRanks[entry.id] = nameQuery.rank(
                    nameScore,
                    preferredElement: preferredElements.contains(
                      oculumNormalizeElementId(entry.elementId),
                    ),
                  );
                  return true;
                }
                return oculumNormalizeText(
                  '${entry.nameIt} ${entry.nameEn} ${entry.speciesNameIt} ${entry.speciesNameEn} ${entry.formTags.join(' ')} ${entry.id} ${entry.elementId} ${entry.presetType} ${entry.descIt} ${monsterBookUsableSkillIds(entry).join(' ')} ${entry.dropIds.join(' ')} ${entry.weaponTags.join(' ')} ${entry.armorTags.join(' ')}',
                ).contains(query);
              })
              .toList(growable: false);
    if (monsterBookFilterCacheKey != filterCacheKey) {
      filtered.sort((a, b) {
        final relevance = (nameRanks[b.id] ?? 0).compareTo(
          nameRanks[a.id] ?? 0,
        );
        return relevance != 0 ? relevance : oculumCompareMonsterBookPower(a, b);
      });
      monsterBookFilterCacheKey = filterCacheKey;
      monsterBookFilterCache = filtered;
    }
    final visible = filtered;
    final forms =
        manualEntries.expand((entry) => entry.formTags).toSet().toList()
          ..sort();

    return gothicPanel(
      borderColor: Colors.greenAccent.shade100,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.menu_book, color: Colors.greenAccent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Monster Book',
                  style: TextStyle(
                    color: Colors.greenAccent.shade100,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                '${manualEntries.length}',
                style: TextStyle(
                  color: tertiaryColor,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          smallInfoText(
            t(
              'Tocca un mostro per consultarlo. Tieni premuto (o fai clic destro) per impostare livello e statistiche e generare la scheda.',
              'Tap a monster to inspect it. Long-press (or right-click) to set its level and stats and generate its sheet.',
            ),
          ),
          const SizedBox(height: 10),
          monsterHabitatFilter(
            monsterBookHabitatFilter,
            (v) => setState(() => monsterBookHabitatFilter = v),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final filter in {
                'all': 'Tutti',
                'known': 'Conosciuti dal party',
                'locked': 'Da sbloccare · solo Master',
              }.entries)
                FilterChip(
                  avatar: Icon(
                    filter.key == 'known'
                        ? Icons.visibility
                        : filter.key == 'locked'
                        ? Icons.visibility_off
                        : Icons.menu_book,
                    size: 18,
                  ),
                  label: Text(filter.value),
                  selected: monsterBookKnowledgeFilter == filter.key,
                  onSelected: (_) =>
                      setState(() => monsterBookKnowledgeFilter = filter.key),
                ),
              FilterChip(
                key: const ValueKey('monster-book-finished'),
                avatar: const Icon(Icons.image_outlined, size: 18),
                label: Text(t('Finiti', 'Finished')),
                tooltip: t(
                  'Mostri con uno sfondo desktop scelto',
                  'Monsters with a selected desktop background',
                ),
                selected: monsterBookFinishedOnly,
                onSelected: (value) =>
                    setState(() => monsterBookFinishedOnly = value),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: monsterBookSearchController,
            decoration: InputDecoration(
              hintText: t(
                'Cerca nome, elemento, tecnica o drop...',
                'Search presets...',
              ),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: monsterBookSearchController.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: t('Pulisci ricerca', 'Clear search'),
                      onPressed: () {
                        monsterBookSearchController.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.clear),
                    ),
              filled: true,
              fillColor: const Color(0xFF0C0E15),
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) => scheduleInputUiRefresh(),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final tier in const [
                'Tutti',
                'Mostro',
                'Facili',
                'Medi',
                'Difficili',
                'Mini Boss',
                'Boss',
                'Creature Minori',
              ])
                ChoiceChip(
                  label: Text(tier),
                  selected: monsterBookTierFilter == tier,
                  onSelected: (_) =>
                      setState(() => monsterBookTierFilter = tier),
                ),
            ],
          ),
          const SizedBox(height: 8),
          // Barra di orientamento rapida: mantiene il Master dentro lo stesso
          // contesto anche con centinaia di preset, senza aprire altre schermate.
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Chip(
                avatar: const Icon(Icons.visibility, size: 16),
                label: Text('${filtered.length} visibili'),
              ),
              Chip(
                avatar: const Icon(Icons.category, size: 16),
                label: Text('${forms.length} forme'),
              ),
              for (final quickForm in forms.take(6))
                FilterChip(
                  label: Text(quickForm),
                  selected: monsterBookTierFilter == quickForm,
                  onSelected: (_) => setState(
                    () => monsterBookTierFilter =
                        monsterBookTierFilter == quickForm
                        ? 'Tutti'
                        : quickForm,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: showMonsterBookEditor,
                icon: const Icon(Icons.add),
                label: Text(t('Aggiungi preset', 'Add preset')),
              ),
              OutlinedButton.icon(
                onPressed:
                    monsterBookCustomEntries.isEmpty &&
                        monsterBookRemovedIds.isEmpty
                    ? null
                    : resetMonsterBookCustomization,
                icon: const Icon(Icons.restart_alt),
                label: Text(t('Ripristina originali', 'Restore originals')),
              ),
            ],
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            key: ValueKey('creature-form-$monsterBookTierFilter'),
            initialValue: forms.contains(monsterBookTierFilter)
                ? monsterBookTierFilter
                : 'Tutte le forme',
            decoration: const InputDecoration(
              labelText: 'Forma della creatura',
            ),
            items: [
              const DropdownMenuItem(
                value: 'Tutte le forme',
                child: Text('Tutte le forme'),
              ),
              for (final form in forms)
                DropdownMenuItem(value: form, child: Text(form)),
            ],
            onChanged: (value) => setState(
              () => monsterBookTierFilter = value == 'Tutte le forme'
                  ? 'Tutti'
                  : value ?? 'Tutti',
            ),
          ),
          smallInfoText(
            '${filtered.length} creature · Potenza totale crescente, dal più debole al più forte. Cerca forma, nome, elemento, Skill e drop.',
          ),
          if (filtered.isEmpty)
            smallInfoText(t('Nessun preset trovato.', 'No presets found.'))
          else
            SizedBox(
              height: min(620.0, max(72.0, visible.length * 72.0)),
              child: ListView.builder(
                key: const PageStorageKey<String>('master_monster_book_list'),
                itemCount: visible.length,
                addAutomaticKeepAlives: false,
                addRepaintBoundaries: true,
                itemExtent: 72,
                itemBuilder: (context, index) {
                  final entry = visible[index];
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onLongPress: () => showMonsterBookQuickSpawnDialog(entry),
                    onSecondaryTap: () =>
                        showMonsterBookQuickSpawnDialog(entry),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B0D13),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color:
                              (entry.isNpc
                                      ? Colors.greenAccent
                                      : Colors.redAccent)
                                  .withValues(alpha: 0.28),
                        ),
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        child: ListTile(
                          dense: true,
                          leading: creatureRecognitionPreview(
                            entry,
                            canEnlarge: true,
                          ),
                          onTap: () => showMonsterBookMechanics(entry),
                          title: Text(
                            entry.nameIt,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          subtitle: Text(
                            'Potenza ${oculumMonsterBookPower(entry)} • ${entry.formTags.join(' / ')} • ${entry.presetType} • ${elementDisplayName(entry.elementId)} • ${monsterBookQuickStatsLabel(entry)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: tertiaryColor,
                              fontSize: 11,
                            ),
                          ),
                          trailing: Wrap(
                            spacing: 2,
                            children: [
                              Tooltip(
                                message: monsterBookPartyKnowsAny(entry.id)
                                    ? 'Il party conosce almeno parte delle informazioni'
                                    : 'Da sbloccare: visibile soltanto al Master',
                                child: Icon(
                                  monsterBookPartyKnowsAny(entry.id)
                                      ? Icons.visibility
                                      : Icons.visibility_off,
                                  color: monsterBookPartyKnowsAny(entry.id)
                                      ? Colors.greenAccent
                                      : Colors.white38,
                                  size: 19,
                                ),
                              ),
                              IconButton(
                                tooltip: t('Genera', 'Generate'),
                                onPressed: () =>
                                    showMonsterBookQuickSpawnDialog(entry),
                                icon: const Icon(
                                  Icons.add_circle_outline,
                                  size: 19,
                                ),
                              ),
                              IconButton(
                                tooltip: t('Modifica', 'Edit'),
                                onPressed: () => showMonsterBookEditor(entry),
                                icon: const Icon(Icons.edit, size: 19),
                              ),
                              IconButton(
                                tooltip: t('Rimuovi', 'Remove'),
                                onPressed: () => removeMonsterBookEntry(entry),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: Colors.redAccent,
                                  size: 19,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          if (visible.length < filtered.length)
            smallInfoText(
              t(
                'Mostrati ${visible.length} di ${filtered.length}: usa la ricerca per restringere.',
                'Showing ${visible.length} of ${filtered.length}: use search to narrow the list.',
              ),
              color: Colors.white54,
            ),
        ],
      ),
    );
  }

  Widget monsterBookPartyPage() {
    final query = oculumNormalizeText(partyBookNameSearch);
    final nameQuery = OculumNameQuery(query);
    final preferredElements = sheetElementsForNameSearch(query);
    final nameRanks = <String, int>{};
    final entries = monsterBookEntries.where((entry) {
      if (!entry.visibleInMonsterBook ||
          (!haPermessiMaster && !monsterBookPartyKnowsAny(entry.id)) ||
          !oculumMonsterMatchesHabitatFilter(entry, partyBookHabitatFilter)) {
        return false;
      }
      if (query.isEmpty) return true;
      if (!monsterBookPartyKnowsName(entry.id)) return false;
      final score = oculumMonsterNameMatchScore(
        entry,
        nameQuery,
        normalize: oculumNormalizeText,
      );
      if (score == 0) return false;
      nameRanks[entry.id] = nameQuery.rank(
        score,
        preferredElement: preferredElements.contains(
          oculumNormalizeElementId(entry.elementId),
        ),
      );
      return true;
    }).toList();
    entries.sort((a, b) {
      final relevance = (nameRanks[b.id] ?? 0).compareTo(nameRanks[a.id] ?? 0);
      if (relevance != 0) return relevance;
      bool known(String id) {
        final k = monsterBookPartyKnowledge(id);
        return k != null &&
                const [
                  'seen',
                  'nameKnown',
                  'weakPoint',
                  'pagePurchased',
                ].any((key) => k[key] == true) ||
            partyHuntsForMonster(id).isNotEmpty;
      }

      final order = (known(b.id) ? 1 : 0).compareTo(known(a.id) ? 1 : 0);
      return order != 0 ? order : a.nameIt.compareTo(b.nameIt);
    });
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          gothicPanel(
            borderColor: tertiaryColor.withValues(alpha: .75),
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(Icons.auto_stories_outlined, color: tertiaryColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Monster Book Party',
                        style: TextStyle(
                          color: primaryColor,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      smallInfoText(
                        'Le scoperte si salvano per campagna e si condividono con il party. Le voci ancora da sbloccare sono visibili soltanto al Master; i nomi non ancora identificati restano «???».',
                      ),
                    ],
                  ),
                ),
                Chip(label: Text('${entries.length}')),
              ],
            ),
          ),
          const SizedBox(height: 10),
          monsterHabitatFilter(
            partyBookHabitatFilter,
            (v) => setState(() => partyBookHabitatFilter = v),
          ),
          TextFormField(
            key: const ValueKey('party_monster_book_name_search'),
            initialValue: partyBookNameSearch,
            onChanged: (value) => setState(() => partyBookNameSearch = value),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              labelText: 'Cerca un nome scoperto',
            ),
          ),
          corruptionBookLink(),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.builder(
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final entry = entries[index];
                final knowledge = monsterBookPartyKnowledge(entry.id);
                final identified = monsterBookPartyKnowsName(entry.id);
                final weakPointKnown = knowledge?['weakPoint'] == true;
                return Card(
                  color: const Color(0xFF0B0D13),
                  shape: RoundedRectangleBorder(
                    side: BorderSide(
                      color: tertiaryColor.withValues(alpha: .28),
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: ListTile(
                    leading: partyMonsterBookPreview(entry, identified),
                    title: Text(
                      identified ? entry.nameIt : '???',
                      style: TextStyle(
                        color: identified ? primaryColor : Colors.white70,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    subtitle: Text(
                      identified
                          ? '${entry.presetType} · ${elementDisplayName(entry.elementId)}${weakPointKnown ? ' · Punto debole scoperto' : ''}'
                          : 'Creatura non identificata · Punto debole: ???',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: partyHuntsForMonster(entry.id).isEmpty
                        ? const Icon(Icons.chevron_right)
                        : Tooltip(
                            message: partyHuntProgressText(entry.id),
                            child: Icon(
                              Icons.monetization_on_outlined,
                              color: tertiaryColor,
                            ),
                          ),
                    onTap: () => showMonsterBookPartyEntry(entry),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget partyMonsterBookPreview(
    MonsterBookEntry entry,
    bool identified, {
    double size = 48,
  }) {
    final knowledge = monsterBookPartyKnowledge(entry.id);
    if (!haPermessiMaster &&
        knowledge?['seen'] != true &&
        knowledge?['pagePurchased'] != true) {
      return monsterBookEntryPreview(entry, size: size);
    }
    return creatureRecognitionPreview(
      entry,
      size: size,
      revealName: identified,
      canEnlarge: true,
    );
  }

  Future<void> showMonsterBookPartyEntry(MonsterBookEntry entry) async {
    var nameDisplayed = false;
    await _showSpeciesDialog(
      permitted: () =>
          entry.visibleInMonsterBook &&
          (haPermessiMaster || monsterBookPartyKnowsAny(entry.id)) &&
          (!nameDisplayed || monsterBookPartyKnowsName(entry.id)),
      builder: (dialog) {
        final knowledge = monsterBookPartyKnowledge(entry.id);
        final identified = monsterBookPartyKnowsName(entry.id);
        nameDisplayed = identified;
        final weakPointKnown = identified && knowledge?['weakPoint'] == true;
        final showPurchasedPage =
            identified && knowledge?['pagePurchased'] == true;
        final knownDropIds = haPermessiMaster
            ? null
            : oculumPartyKnownMonsterDropIds(partyChest, entry.id);
        return AlertDialog(
          backgroundColor: const Color(0xFF11121A),
          title: Text(identified ? entry.nameIt : '???'),
          content: SizedBox(
            width: 620,
            child: OculumMonsterBookPage(
              monster: entry,
              purchased: showPurchasedPage,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        partyMonsterBookPreview(entry, identified, size: 72),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            identified
                                ? '${entry.presetType} · ${elementDisplayName(entry.elementId)}'
                                : 'Creatura non identificata. Combattendola o consultando una pagina del Monster Book registrerai le informazioni scoperte.',
                          ),
                        ),
                      ],
                    ),
                    if (showPurchasedPage) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Potenza base · Livello 0: ${oculumMonsterBookBasePowerAtLevelZero(entry)}',
                        style: TextStyle(
                          color: tertiaryColor,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Calcolata sulle statistiche base della voce, senza i punti di Livello e Grado.',
                      ),
                    ],
                    if (identified)
                      monsterReadingOverview(
                        entry,
                        weakPointKnown: weakPointKnown,
                        knownDropIds: knownDropIds,
                      )
                    else
                      Text(
                        monsterKillCountLabel(entry.id),
                        style: TextStyle(color: tertiaryColor),
                      ),
                    if (partyHuntsForMonster(entry.id).isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        partyHuntProgressText(entry.id),
                        style: TextStyle(color: tertiaryColor),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Text(
                      t(
                        'Punto debole e Precisione',
                        'Weak point and Precision',
                      ),
                      style: TextStyle(
                        color: tertiaryColor,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (weakPointKnown) ...[
                      // Older entries and Master edits may include their own
                      // label and punctuation. Display the saved text as is.
                      Text(
                        linguaInglese && entry.weakPointEn.trim().isNotEmpty
                            ? entry.weakPointDescriptionEn
                            : entry.weakPointDescriptionIt,
                      ),
                      Text(
                        t(
                          'Puoi mirare al punto debole con Precisione. Il tiro segue le regole normali e può fallire.',
                          'You can target the weak point with Precision. The usual roll still applies and can miss.',
                        ),
                      ),
                    ] else
                      Text(
                        t(
                          'Punto debole: ???\nIl party deve scoprirlo o acquistare la pagina per poterlo mirare con Precisione.',
                          'Weak point: ???\nThe party must discover it or buy the page before targeting it with Precision.',
                        ),
                      ),
                    if (identified) ...[
                      const SizedBox(height: 14),
                      Text(
                        'Resistenze e vulnerabilità',
                        style: TextStyle(
                          color: tertiaryColor,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _speciesSummary(entry),
                      const SizedBox(height: 12),
                      monsterReadingAbilities(
                        entry,
                        knownDropIds: knownDropIds,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Chiudi'),
            ),
          ],
        );
      },
    );
  }

  int masterDashboardEnemyMaxHpAt(int index) {
    if (index < 0 || index >= schedePersonaggio.length) return 1;
    return sheetMaxHpForDeathAt(index);
  }

  void setMasterEnemyLayerValue(int index, String key, int value) {
    if (index < 0 || index >= schedePersonaggio.length) return;
    final cleanValue = key == 'hpTemp'
        ? value.clamp(0, oculumTemporaryHpLimit).toInt()
        : max(0, value);
    final clean = cleanValue.toString();
    if (key == 'scudo') {
      final previous = index == schedaCorrente
          ? leggiNumero(scudoController)
          : readIntValue(schedePersonaggio[index][key]);
      final surge = index == schedaCorrente
          ? progressionSurge
          : OculumProgressionSurge.fromJson(
              schedePersonaggio[index]['progressionSurge'],
            );
      surge.shield = max(0, surge.shield - max(0, previous - cleanValue));
      schedePersonaggio[index]['progressionSurge'] = surge.toJson();
    }
    schedePersonaggio[index][key] = clean;
    if (index == schedaCorrente) {
      switch (key) {
        case 'currentHp':
          currentHpController.text = clean;
          break;
        case 'hpTemp':
          hpTempController.text = clean;
          break;
        case 'scudo':
          scudoController.text = clean;
          break;
        case 'scudoOculum':
          scudoOculumController.text = clean;
          break;
      }
    }
  }

  void applyMasterEnemyQuickHpAction(
    int index, {
    int damage = 0,
    int heal = 0,
    bool ko = false,
    bool critical = false,
  }) {
    if (index < 0 || index >= schedePersonaggio.length) return;
    if ((damage > 0 || critical || ko) &&
        isVentusBodyProtected(schedePersonaggio[index])) {
      return;
    }
    if (isVentusCoreToken(schedePersonaggio[index]) &&
        sheetCurrentHpForDeathAt(index) == 0) {
      return;
    }
    final maxHpEnemy = masterDashboardEnemyMaxHpAt(index);
    var hp = sheetIntValueAt(index, 'currentHp', fallback: maxHpEnemy);
    var tempHp = sheetIntValueAt(index, 'hpTemp');
    var shield = sheetIntValueAt(index, 'scudo');
    var oculumShield = sheetIntValueAt(index, 'scudoOculum');
    final originalHp = hp;
    final incomingDamage = max(0, damage + (critical ? 5 : 0));
    final totalDamage = redirectNecromancerDamage(index, incomingDamage);
    final necromancerAbsorbed = incomingDamage - totalDamage;
    if (totalDamage > 0 || ko) {
      if (index == schedaCorrente) {
        interruptArtAwakening();
      } else {
        for (final raw
            in schedePersonaggio[index]['arti'] as List? ?? const []) {
          if (raw is Map && raw['switchPhase'] == 'risveglio') {
            raw['switchPhase'] = 'interrotto';
          }
        }
      }
    }
    var remaining = totalDamage;

    if (ko) {
      hp = 0;
      tempHp = 0;
      shield = 0;
      oculumShield = 0;
    } else if (remaining > 0) {
      final oculumAbsorbed = min(oculumShield, remaining);
      oculumShield -= oculumAbsorbed;
      remaining -= oculumAbsorbed;
      final shieldAbsorbed = min(shield, remaining);
      shield -= shieldAbsorbed;
      remaining -= shieldAbsorbed;
      final tempAbsorbed = min(tempHp, remaining);
      tempHp -= tempAbsorbed;
      remaining -= tempAbsorbed;
      hp = max(0, hp - remaining);
    } else if (heal > 0) {
      hp = min(maxHpEnemy, hp + heal);
    }

    setState(() {
      setMasterEnemyLayerValue(index, 'currentHp', hp);
      setMasterEnemyLayerValue(index, 'hpTemp', tempHp);
      setMasterEnemyLayerValue(index, 'scudo', shield);
      setMasterEnemyLayerValue(index, 'scudoOculum', oculumShield);
      risultato = ko
          ? t(
              '${nomeSchedaPersonaggio(index)} mandato a 0 HP dal pannello Master.',
              '${nomeSchedaPersonaggio(index)} set to 0 HP from the Master panel.',
            )
          : totalDamage > 0
          ? t(
              '${nomeSchedaPersonaggio(index)}: $incomingDamage danni rapidi${critical ? ' (critico)' : ''}${necromancerAbsorbed > 0 ? ', $necromancerAbsorbed assorbiti dai servitori' : ''}, HP $originalHp -> $hp.',
              '${nomeSchedaPersonaggio(index)}: $incomingDamage quick damage${critical ? ' (critical)' : ''}${necromancerAbsorbed > 0 ? ', $necromancerAbsorbed absorbed by thralls' : ''}, HP $originalHp -> $hp.',
            )
          : t(
              '${nomeSchedaPersonaggio(index)}: cura rapida +$heal, HP $originalHp -> $hp.',
              '${nomeSchedaPersonaggio(index)}: quick heal +$heal, HP $originalHp -> $hp.',
            );
    });
    if (index == schedaCorrente) {
      applicaFaseCapobrancoSeServe();
      salvaSchedaCorrenteInMemoria();
    } else {
      oculumApplyPackLeaderPhase(
        schedePersonaggio[index],
        maximumHp: maxHpEnemy,
      );
    }
    if (isVentusCoreToken(schedePersonaggio[index]) ||
        schedePersonaggio[index]['ventusIntangible'] != null) {
      syncMasterInitiativeTokenDeathFromSheet(index);
      sendRealtimeInitiativeSnapshotIfPublished();
    }
    aggiungiLog(risultato);
    programmaSalvataggio();
  }

  Widget masterEnemyVitalBar(int index) {
    final maxHpEnemy = masterDashboardEnemyMaxHpAt(index);
    final hp = sheetIntValueAt(index, 'currentHp', fallback: maxHpEnemy);
    final tempHp = sheetIntValueAt(index, 'hpTemp');
    final shield = sheetIntValueAt(index, 'scudo');
    final oculumShield = sheetIntValueAt(index, 'scudoOculum');
    final total = max(1, maxHpEnemy + tempHp + shield + oculumShield);
    double fraction(int value) => (max(0, value) / total).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 8,
            child: Row(
              children: [
                Expanded(
                  flex: max(1, (fraction(hp) * 1000).round()),
                  child: Container(color: Colors.redAccent),
                ),
                if (tempHp > 0)
                  Expanded(
                    flex: max(1, (fraction(tempHp) * 1000).round()),
                    child: Container(color: Colors.purpleAccent),
                  ),
                if (shield > 0)
                  Expanded(
                    flex: max(1, (fraction(shield) * 1000).round()),
                    child: Container(color: Colors.lightBlueAccent),
                  ),
                if (oculumShield > 0)
                  Expanded(
                    flex: max(1, (fraction(oculumShield) * 1000).round()),
                    child: Container(color: oculumStatFormulaColor),
                  ),
                Expanded(
                  flex: max(
                    1,
                    ((1 -
                                    fraction(hp) -
                                    fraction(tempHp) -
                                    fraction(shield) -
                                    fraction(oculumShield))
                                .clamp(0.0, 1.0) *
                            1000)
                        .round(),
                  ),
                  child: Container(color: Colors.white10),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        smallInfoText(
          'HP $hp/$maxHpEnemy  T $tempHp  S $shield  SO $oculumShield',
          color: Colors.white70,
        ),
      ],
    );
  }

  Widget masterEnemyQuickHpButtons(int index) {
    Widget valueField({
      required TextEditingController controller,
      required String label,
      required Color color,
    }) {
      return SizedBox(
        width: 86,
        child: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
          ),
          decoration: InputDecoration(
            isDense: true,
            labelText: label,
            labelStyle: TextStyle(color: color),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 8,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: color.withValues(alpha: 0.5)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: color, width: 1.3),
            ),
          ),
        ),
      );
    }

    Widget actionButton({
      required String label,
      required IconData icon,
      required VoidCallback onPressed,
      Color? color,
    }) {
      return OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 15),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          visualDensity: VisualDensity.compact,
          foregroundColor: color ?? Colors.white,
          side: BorderSide(
            color: (color ?? Colors.white).withValues(alpha: 0.45),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        ),
      );
    }

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        valueField(
          controller: masterEnemyDamageController,
          label: t('Danno', 'Damage'),
          color: Colors.redAccent,
        ),
        actionButton(
          label: t('Danno', 'Damage'),
          icon: Icons.remove,
          color: Colors.redAccent,
          onPressed: () => applyMasterEnemyQuickHpAction(
            index,
            damage: max(0, readIntValue(masterEnemyDamageController.text)),
          ),
        ),
        actionButton(
          label: 'Crit',
          icon: Icons.auto_awesome,
          color: primaryColor,
          onPressed: () => applyMasterEnemyQuickHpAction(
            index,
            damage: max(0, readIntValue(masterEnemyDamageController.text)),
            critical: true,
          ),
        ),
        valueField(
          controller: masterEnemyHealController,
          label: t('Cura', 'Heal'),
          color: Colors.greenAccent,
        ),
        actionButton(
          label: t('Cura', 'Heal'),
          icon: Icons.add,
          color: Colors.greenAccent,
          onPressed: () => applyMasterEnemyQuickHpAction(
            index,
            heal: max(0, readIntValue(masterEnemyHealController.text)),
          ),
        ),
        actionButton(
          label: 'KO',
          icon: Icons.block,
          color: Colors.white70,
          onPressed: () => applyMasterEnemyQuickHpAction(index, ko: true),
        ),
        if (modalitaMaster || isMasterHost || realtimeIsMasterRole)
          actionButton(
            label: t('Punti Ciechi · Master', 'Blind spots · Master'),
            icon: Icons.visibility_off,
            color: tertiaryColor,
            onPressed: () => openMasterBlindSpot(index),
          ),
      ],
    );
  }

  Future<void> openMasterBlindSpot(int index) async {
    if (!modalitaMaster && !isMasterHost && !realtimeIsMasterRole) return;
    final key = '$activeCampaignId:${sheetTagAt(index)}';
    final data = masterBlindSpots.putIfAbsent(key, () {
      final text = oculumNormalizeText(
        '${schedePersonaggio[index]['nome']} ${schedePersonaggio[index]['background']}',
      );
      final point = text.contains('slime')
          ? 'Nucleo gelatinoso'
          : text.contains('mammuth')
          ? 'Articolazione sotto la zanna'
          : text.contains('forest') || text.contains('legno')
          ? 'Giuntura scoperta fra le placche del tronco'
          : text.contains('golem')
          ? 'Giunto che protegge il nucleo'
          : text.contains('angel')
          ? 'Attaccatura delle ali'
          : 'Articolazione esposta durante l’attacco';
      return {'name': point, 'hits': 0, 'fragilityPerHit': 10};
    });
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: Text('Punto Cieco — ${nomeSchedaPersonaggio(index)}'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Riservato al Master. Il bonus si applica soltanto ai colpi dichiarati su questo punto.',
                ),
                TextFormField(
                  initialValue: '${data['name']}',
                  decoration: const InputDecoration(labelText: 'Punto Cieco'),
                  onChanged: (value) => data['name'] = value,
                ),
                TextFormField(
                  initialValue: '${data['fragilityPerHit']}',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Fragilità aggiunta per colpo (%)',
                  ),
                  onChanged: (value) => data['fragilityPerHit'] = max(
                    0,
                    int.tryParse(value) ?? 10,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  initialValue: masterEnemyDamageController.text,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Danno del colpo prima della fragilità',
                    helperText:
                        'Il danno segue scudo, armatura e vita esistenti.',
                  ),
                  onChanged: (value) => refresh(() {
                    masterEnemyDamageController.text = value;
                  }),
                ),
                Text(
                  '${data['hits']} colpi · +${(readIntValue(data['hits']) + 1) * readIntValue(data['fragilityPerHit'])}% al prossimo colpo localizzato',
                ),
                Text(
                  'Danno prossimo colpo: ${oculumBlindSpotDamage(readIntValue(masterEnemyDamageController.text), readIntValue(data['hits']), readIntValue(data['fragilityPerHit']))}',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => refresh(() {
                data['hits'] = max(0, readIntValue(data['hits']) - 1);
                programmaSalvataggio();
              }),
              child: const Text('Riduci contatore'),
            ),
            FilledButton(
              onPressed: () {
                final base = max(
                  0,
                  readIntValue(masterEnemyDamageController.text),
                );
                if (base <= 0) return;
                final damage = oculumBlindSpotDamage(
                  base,
                  readIntValue(data['hits']),
                  readIntValue(data['fragilityPerHit']),
                );
                applyMasterEnemyQuickHpAction(index, damage: damage);
                refresh(() => data['hits'] = readIntValue(data['hits']) + 1);
                programmaSalvataggio();
              },
              child: const Text('Colpisci il Punto Cieco'),
            ),
            TextButton(
              onPressed: () {
                programmaSalvataggio();
                Navigator.pop(dialogContext);
              },
              child: const Text('Chiudi'),
            ),
          ],
        ),
      ),
    );
    programmaSalvataggio();
  }

  Widget masterDashboardEnemyCard(int index) {
    return Container(
      key: ValueKey('master_enemy_card_${sheetTagAt(index)}'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.redAccent.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.55)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          masterPartyAvatar(index, size: 42),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nomeSchedaPersonaggio(index),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                smallInfoText(
                  'VC +${sheetRollBonusAt(index, 'vc')} - CM +${sheetRollBonusAt(index, 'cm')} - INI +${sheetRollBonusAt(index, 'iniziativa')}',
                  color: Colors.redAccent,
                ),
                const SizedBox(height: 7),
                masterEnemyVitalBar(index),
                necromancerServantsStatus(index),
                const SizedBox(height: 7),
                masterPartyQuickRolls(index),
                const SizedBox(height: 7),
                masterEnemyQuickHpButtons(index),
              ],
            ),
          ),
          IconButton(
            tooltip: t('Rimetti alleato', 'Mark ally'),
            onPressed: () => setSheetSideOverride(index, 'ally'),
            icon: const Icon(Icons.shield, color: Colors.greenAccent),
          ),
        ],
      ),
    );
  }

  Widget masterDashboardEnemiesPanel({bool compactNote = false}) {
    final enemies = masterPartyIndexes()
        .where((index) => sheetSideAt(index) == 'enemy')
        .toList();

    return gothicPanel(
      borderColor: Colors.redAccent,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.flash_on, color: Colors.redAccent, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t('Nemici in scena', 'Enemies in scene'),
                  style: const TextStyle(
                    color: Colors.redAccent,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                '${enemies.length}',
                style: const TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          if (!compactNote || enemies.isNotEmpty) ...[
            const SizedBox(height: 7),
            smallInfoText(
              enemies.isEmpty
                  ? t(
                      'Nessun nemico nel party Master.',
                      'No enemies in the Master party.',
                    )
                  : t(
                      'Nemici pronti per iniziativa e tiri rapidi.',
                      'Enemies ready for initiative and quick rolls.',
                    ),
            ),
          ],
          if (enemies.isNotEmpty) ...[
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 760 ? 2 : 1;
                const gap = 8.0;
                final itemWidth =
                    (constraints.maxWidth - gap * (columns - 1)) / columns;

                if (enemies.length > 8) {
                  return SizedBox(
                    height: min(
                      720.0,
                      max(260.0, MediaQuery.sizeOf(context).height * .65),
                    ),
                    child: ListView.builder(
                      key: sheetScrollKey('master_enemy_cards'),
                      primary: false,
                      // Retain compatibility with Flutter versions before scrollCacheExtent.
                      // ignore: deprecated_member_use
                      cacheExtent: 180,
                      itemCount: (enemies.length / columns).ceil(),
                      itemBuilder: (context, row) => Padding(
                        padding: const EdgeInsets.only(bottom: gap),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (
                              var column = 0;
                              column < columns;
                              column++
                            ) ...[
                              if (column > 0) const SizedBox(width: gap),
                              SizedBox(
                                width: itemWidth,
                                child: row * columns + column < enemies.length
                                    ? masterDashboardEnemyCard(
                                        enemies[row * columns + column],
                                      )
                                    : null,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final index in enemies)
                      SizedBox(
                        width: itemWidth,
                        child: masterDashboardEnemyCard(index),
                      ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget masterDashboardQuickSheetPanel() {
    if (!haPermessiMaster) {
      return const SizedBox.shrink();
    }

    final generatorPresets =
        <
          ({
            String label,
            String type,
            String side,
            bool enemy,
            IconData icon,
            Color color,
          })
        >[
          (
            label: 'NPC',
            type: 'NPC',
            side: 'neutral',
            enemy: false,
            icon: Icons.record_voice_over,
            color: Colors.lightBlueAccent,
          ),
          (
            label: t('Nemico', 'Enemy'),
            type: 'NPC',
            side: 'enemy',
            enemy: true,
            icon: Icons.person_off,
            color: Colors.redAccent,
          ),
          (
            label: t('Mostro', 'Monster'),
            type: 'Mostro',
            side: 'enemy',
            enemy: true,
            icon: Icons.flash_on,
            color: Colors.deepOrangeAccent,
          ),
          (
            label: t('Mini Boss', 'Mini Boss'),
            type: 'Mostro Mini Boss',
            side: 'enemy',
            enemy: true,
            icon: Icons.warning_amber,
            color: Colors.orangeAccent,
          ),
          (
            label: t('Boss', 'Boss'),
            type: 'Mostro Boss',
            side: 'enemy',
            enemy: true,
            icon: Icons.whatshot,
            color: tertiaryColor,
          ),
        ];
    final folliaUnlocked = haPermessiMaster || folliaGeneratoreSbloccato();
    final folliaTotal = folliaPartyTotale();
    final folliaChance = folliaIncontroPercentuale();

    Future<void> createQuickSheet({bool randomStats = false}) async {
      final input = quickSheetMonsterIdController.text.trim();
      if (!haPermessiMaster || input.isEmpty) {
        await creaSchedaRapidaMaster(randomizzaPuntiMostro: randomStats);
        return;
      }
      final source = oculumLookupMonsterId(input).exact;
      if (source == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Scegli un mostro con TAB o con la lente accanto al campo.',
                'Choose a monster with TAB or the search button by the field.',
              ),
            ),
          ),
        );
        return;
      }
      quickSheetMonsterIdController.text = source.id;
      await creaSchedaRapidaMaster(
        forcedType: source.presetType,
        fallbackName: source.nameIt,
        monsterBookSource: source,
        randomizzaPuntiMostro: randomStats,
      );
    }

    return gothicPanel(
      borderColor: tertiaryColor,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t('Crea Scheda Rapida', 'Create Quick Sheet'),
            style: TextStyle(
              color: tertiaryColor,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 7),
          smallInfoText(
            t(
              'Generatore semplificato da Master: crea NPC, nemici, mostri, mini boss e boss gia bilanciati sul party selezionato.',
              'Simplified Master generator: create NPCs, enemies, monsters, mini bosses and bosses already balanced on the selected party.',
            ),
          ),
          const SizedBox(height: 10),
          campoTesto(
            label: t('Nome nuova scheda', 'New sheet name'),
            controller: quickSheetNameController,
            numero: false,
          ),
          if (haPermessiMaster) ...[
            const SizedBox(height: 10),
            OculumMonsterIdField(
              key: const ValueKey('quick_sheet_monster_id'),
              controller: quickSheetMonsterIdController,
              lookup: (query) => oculumLookupMonsterId(
                query,
                preferredElements: sheetElementsForNameSearch(query),
              ),
              english: linguaInglese,
            ),
          ],
          const SizedBox(height: 10),
          quickNpcSkillPanel(),
          const SizedBox(height: 10),
          campoTesto(
            label: t(
              'Descrizione / prompt mostro',
              'Monster description / prompt',
            ),
            controller: quickSheetDescriptionController,
            numero: false,
            maxLines: 3,
            helper: t(
              'Usata per scegliere tipo danno, difesa, skill, Art e note in turnistica.',
              'Used to choose damage type, defense, skills, Art and initiative notes.',
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: quickSheetType,
            isExpanded: true,
            dropdownColor: const Color(0xFF11131A),
            decoration: fieldDecoration(
              t('Tipo nuova scheda', 'New sheet type'),
            ),
            items: tipiScheda
                .map(
                  (tipo) =>
                      DropdownMenuItem<String>(value: tipo, child: Text(tipo)),
                )
                .toList(),
            onChanged: (value) {
              if (value == null) return;
              setState(() => quickSheetType = value);
            },
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final quantity = campoTesto(
                label: t('Quantita', 'Amount'),
                controller: quickSheetCountController,
                helper: '1-10',
              );
              final art = DropdownButtonFormField<String>(
                initialValue: quickSheetArtMode,
                isExpanded: true,
                dropdownColor: const Color(0xFF11131A),
                decoration: fieldDecoration('Art'),
                items: const [
                  DropdownMenuItem(value: 'random', child: Text('Random')),
                  DropdownMenuItem(value: 'none', child: Text('Solo skill')),
                  DropdownMenuItem(
                    value: 'martial',
                    child: Text('Martial Art'),
                  ),
                  DropdownMenuItem(value: 'oculum', child: Text('Oculum Art')),
                  DropdownMenuItem(value: 'emblem', child: Text('Emblem Art')),
                  DropdownMenuItem(
                    value: 'illness',
                    child: Text('Illness Art'),
                  ),
                  DropdownMenuItem(value: 'grimorio', child: Text('Grimorio')),
                  DropdownMenuItem(
                    value: 'defiled',
                    child: Text('Defiled Art'),
                  ),
                  DropdownMenuItem(value: 'null', child: Text('Null Art')),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => quickSheetArtMode = value);
                  }
                },
              );
              if (constraints.maxWidth < 420) {
                return Column(
                  children: [quantity, const SizedBox(height: 8), art],
                );
              }
              return Row(
                children: [
                  Expanded(child: quantity),
                  const SizedBox(width: 8),
                  Expanded(child: art),
                ],
              );
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: quickSheetAddToInitiative,
            onChanged: (value) =>
                setState(() => quickSheetAddToInitiative = value),
            title: Text(t('Inserisci in turnistica', 'Add to initiative')),
            subtitle: Text(
              t(
                'I nemici generati entrano gia pronti con note modificabili.',
                'Generated enemies enter ready with editable notes.',
              ),
            ),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final itemWidth = constraints.maxWidth >= 520
                  ? (constraints.maxWidth - 16) / 3
                  : constraints.maxWidth >= 340
                  ? (constraints.maxWidth - 8) / 2
                  : constraints.maxWidth;

              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in generatorPresets)
                    SizedBox(
                      width: itemWidth,
                      child: ElevatedButton.icon(
                        onPressed: () => creaSchedaRapidaMaster(
                          forcedType: preset.type,
                          fallbackName: preset.label,
                          sideOverride: preset.side,
                          forceEnemyProfile: preset.enemy,
                        ),
                        icon: Icon(preset.icon, size: 18),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: preset.color.withValues(alpha: 0.92),
                          foregroundColor:
                              preset.color.computeLuminance() > 0.45
                              ? Colors.black
                              : Colors.white,
                          minimumSize: const Size.fromHeight(40),
                        ),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(preset.label),
                        ),
                      ),
                    ),
                  SizedBox(
                    width: itemWidth,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        quickSheetNameController.text = 'Patalpa Dolce';
                        quickSheetDescriptionController.text =
                            'Patalpa Dolce, creatura sotterranea prelibata e malvagia con pala viva.';
                        quickSheetArtMode = 'random';
                        creaSchedaRapidaMaster(
                          forcedType: 'Mostro',
                          fallbackName: 'Patalpa Dolce',
                          sideOverride: 'enemy',
                          forceEnemyProfile: true,
                        );
                      },
                      icon: const Icon(Icons.grass, size: 18),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Patalpa Dolce'),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          Text(
            t('Generatore Follia', 'Madness generator'),
            style: const TextStyle(
              color: Colors.purpleAccent,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          smallInfoText(
            folliaUnlocked
                ? t(
                    'Party Follia $folliaTotal: errati disponibili. Chance suggerita $folliaChance%. Per moddare, aggiungi preset in folliaGeneratorPresets o scrivi un prompt con Follia/Illness/errato.',
                    'Party Madness $folliaTotal: wrong ghosts available. Suggested chance $folliaChance%. For modding, add presets in folliaGeneratorPresets or write a prompt with Madness/Illness/wrong ghost.',
                  )
                : t(
                    'Bloccato: serve almeno 1 Follia nel party prima di generare mostri fantasma errati.',
                    'Locked: the party needs at least 1 Madness before generating wrong ghost monsters.',
                  ),
            color: folliaUnlocked
                ? Colors.purpleAccent.shade100
                : Colors.white54,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final preset in folliaGeneratorPresets())
                OutlinedButton.icon(
                  onPressed: folliaUnlocked
                      ? () => creaSchedaRapidaFollia(preset.id)
                      : null,
                  icon: Icon(
                    preset.id == 'three_women'
                        ? Icons.groups_3
                        : Icons.psychology_alt,
                    size: 18,
                  ),
                  label: Text(preset.label),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            t('Mostri sistema', 'System monsters'),
            style: TextStyle(
              color: Colors.greenAccent.shade100,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          smallInfoText(
            t(
              'Preset senza immagini imposte: puoi aggiungerle dal Monster Book. Skill, Art e note restano modificabili dal Master.',
              'Presets have no forced images: add them from the Monster Book. Skills, Art and notes remain editable by the Master.',
            ),
          ),
          const SizedBox(height: 8),
          Builder(
            builder: (context) {
              final presets = monsterBookEntries
                  .where((preset) => !systemMonsterPresetIsVariantId(preset.id))
                  .toList(growable: false);
              final selected =
                  presets.any(
                    (preset) => preset.id == selectedSystemMonsterPresetId,
                  )
                  ? selectedSystemMonsterPresetId
                  : presets.isEmpty
                  ? null
                  : presets.first.id;
              if (selected != null &&
                  selectedSystemMonsterPresetId != selected) {
                selectedSystemMonsterPresetId = selected;
                selectedSystemMonsterVariantId = '';
              }
              final forms = selected == null
                  ? const <MonsterBookEntry>[]
                  : systemMonsterPresetForms(selected);
              final selectedVariant =
                  forms.any(
                    (entry) => entry.id == selectedSystemMonsterVariantId,
                  )
                  ? selectedSystemMonsterVariantId
                  : '';
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: t(
                              'Preset Monster Book',
                              'Monster Book preset',
                            ),
                            border: const OutlineInputBorder(),
                          ),
                          child: OculumMonsterPicker(
                            key: const ValueKey('master_monster_preset'),
                            entries: presets,
                            selectedId: selected ?? '',
                            preferredElements: usableSheetSearchElements,
                            showDescriptions: true,
                            allowClear: false,
                            english: linguaInglese,
                            onSelected: (value) {
                              setState(() {
                                selectedSystemMonsterPresetId = value;
                                selectedSystemMonsterVariantId = '';
                              });
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: t('Crea dal preset', 'Create from preset'),
                        onPressed: selected == null
                            ? null
                            : () => creaSchedaRapidaMostroSistema(
                                selected,
                                requestedVariantId: selectedVariant,
                              ),
                        icon: const Icon(Icons.add_circle),
                      ),
                    ],
                  ),
                  if (forms.length > 1) ...[
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: selectedVariant,
                      isExpanded: true,
                      itemHeight: null,
                      dropdownColor: backgroundMidColor,
                      decoration: InputDecoration(
                        labelText: t(
                          'Forma — casuale o scelta',
                          'Form — random or selected',
                        ),
                        border: const OutlineInputBorder(),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: '',
                          child: Text(t('Casuale fra le forme', 'Random form')),
                        ),
                        for (final form in forms)
                          DropdownMenuItem(
                            value: form.id,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: OculumMonsterChoiceLabel(
                                entry: form,
                                english: linguaInglese,
                                title: form.id == forms.first.id
                                    ? '${t(form.nameIt, form.nameEn)} — base'
                                    : null,
                              ),
                            ),
                          ),
                      ],
                      onChanged: (value) => setState(
                        () => selectedSystemMonsterVariantId = value ?? '',
                      ),
                    ),
                    const SizedBox(height: 5),
                    smallInfoText(
                      t(
                        'Casuale estrae una sola forma del mostro quando crei la scheda.',
                        'Random chooses one monster form when the sheet is created.',
                      ),
                      color: Colors.white54,
                    ),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final encounter in const [
                ('Molto facile', 'Mostro', 2),
                ('Facile', 'Mostro', 3),
                ('Medio', 'Mostro', 4),
                ('Difficile', 'Mostro Mini Boss', 5),
                ('Oculum', 'Mostro Boss', 6),
              ])
                OutlinedButton.icon(
                  onPressed: () {
                    quickSheetNameController.text =
                        encounter.$1 == 'Molto facile'
                        ? 'Creatura innocua'
                        : 'Incontro ${encounter.$1}';
                    quickSheetDescriptionController.text =
                        encounter.$1 == 'Molto facile'
                        ? 'Mostri carini e quasi innocui, piu curiosi che aggressivi.'
                        : 'Incontro ${encounter.$1} generato dal Master.';
                    quickSheetCountController.text = min(
                      10,
                      encounter.$3,
                    ).toString();
                    creaSchedaRapidaMaster(
                      forcedType: encounter.$2,
                      fallbackName: quickSheetNameController.text,
                      sideOverride: 'enemy',
                      forceEnemyProfile: true,
                    );
                  },
                  icon: const Icon(Icons.auto_fix_high, size: 18),
                  label: Text(encounter.$1),
                ),
            ],
          ),
          const SizedBox(height: 10),
          smallInfoText(
            t(
              'Il campo Tipo sotto resta per casi speciali come Personaggio o Alleato.',
              'The Type field below stays for special cases such as Character or Ally.',
            ),
            color: Colors.white54,
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 360;
              final level = campoTesto(
                label: t('Livello iniziale', 'Starting level'),
                controller: quickSheetLevelController,
              );
              final grade = quickSheetType.toLowerCase().contains('mostro')
                  ? ValueListenableBuilder<TextEditingValue>(
                      valueListenable: quickSheetLevelController,
                      builder: (context, value, _) => Text(
                        'Grado automatico: ${oculumGradeForLevel(max(0, int.tryParse(value.text) ?? 0))}',
                      ),
                    )
                  : campoTesto(
                      label: t('Grado iniziale', 'Starting grade'),
                      controller: quickSheetGradeController,
                    );

              if (narrow) {
                return Column(
                  children: [level, const SizedBox(height: 8), grade],
                );
              }

              return Row(
                children: [
                  Expanded(child: level),
                  const SizedBox(width: 8),
                  Expanded(child: grade),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Builder(
            builder: (context) {
              final typeIsMonster = quickSheetType.toLowerCase().contains(
                'mostro',
              );
              final enteredLevel = max(
                0,
                leggiNumero(quickSheetLevelController),
              );
              final enteredGrade = max(
                0,
                leggiNumero(quickSheetGradeController),
              );
              final pointBudget = typeIsMonster
                  ? quickMonsterStatBudget(
                      quickSheetType,
                      enteredLevel,
                      enteredGrade,
                    )
                  : 0;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (typeIsMonster)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: smallInfoText(
                        t(
                          'Punti effettivi da assegnare: $pointBudget (livello × ${oculumMonsterStatPointsPerLevel(quickSheetType) + 3}, inclusa compensazione Titoli, + grado × ${oculumMonsterStatPointsPerGrade(quickSheetType)}). Distribuzione automatica in base alle Skill e alle Art.',
                          'Effective points to assign: $pointBudget (level × ${oculumMonsterStatPointsPerLevel(quickSheetType)} + grade × ${oculumMonsterStatPointsPerGrade(quickSheetType)}). Stats are assigned from Skills and Arts.',
                        ),
                      ),
                    ),
                  _quickRiteOptions(),
                  ElevatedButton.icon(
                    onPressed: createQuickSheet,
                    icon: const Icon(Icons.add_circle),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: tertiaryColor,
                      foregroundColor: tertiaryColor.computeLuminance() > 0.45
                          ? Colors.black
                          : Colors.white,
                      minimumSize: const Size.fromHeight(44),
                    ),
                    label: Text(t('Crea scheda', 'Create sheet')),
                  ),
                  if (typeIsMonster) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => createQuickSheet(randomStats: true),
                      icon: const Icon(Icons.casino),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: secondaryColor,
                        minimumSize: const Size.fromHeight(44),
                      ),
                      label: Text(
                        t(
                          'Crea e assegna punti casualmente',
                          'Create and randomly assign points',
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget masterDashboardQuickControlsPanel() {
    return gothicPanel(
      borderColor: tertiaryColor,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t('Controlli rapidi', 'Quick controls'),
            style: TextStyle(
              color: tertiaryColor,
              fontWeight: FontWeight.w900,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 10),
          sheetAssignmentControls(),
          ElevatedButton.icon(
            onPressed: controllaTitoliDelFatoAutomatici,
            icon: const Icon(Icons.auto_awesome),
            style: ElevatedButton.styleFrom(
              backgroundColor: tertiaryColor,
              foregroundColor: tertiaryColor.computeLuminance() > 0.45
                  ? Colors.black
                  : Colors.white,
              minimumSize: const Size.fromHeight(44),
            ),
            label: Text(
              t(
                'Controlla Titoli del Fato dalle Art',
                'Check Fate Titles from Arts',
              ),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: setMasterOnlineDifficulty,
            icon: const Icon(Icons.rule),
            label: const Text('Imposta DT a uno o più Player'),
          ),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: randomizzaStatsBilanciate,
            icon: const Icon(Icons.casino),
            style: ElevatedButton.styleFrom(
              backgroundColor: secondaryColor,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(44),
            ),
            label: Text(
              t('Redistribuisci punti posseduti', 'Redistribute owned points'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> setMasterOnlineDifficulty() async {
    if (!modalitaMaster && !realtimeIsMasterRole && !isMasterHost) return;
    final candidates = schedePersonaggio
        .asMap()
        .entries
        .where((entry) => entry.value['realtimeSharedSheet'] == true)
        .toList();
    final selected = <String>{};
    final input = TextEditingController(text: '0');
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, refresh) => AlertDialog(
            title: const Text('DT dei Player'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: input,
                      onChanged: (_) => refresh(() {}),
                      keyboardType: const TextInputType.numberWithOptions(
                        signed: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'DT: positiva rende il tiro più difficile',
                      ),
                    ),
                    if (candidates.isEmpty)
                      const Text('Nessuna scheda Player ricevuta.'),
                    TextButton(
                      onPressed: () => refresh(
                        () => selected.addAll(
                          candidates.map((entry) => sheetTagAt(entry.key)),
                        ),
                      ),
                      child: const Text('Seleziona tutti'),
                    ),
                    for (final entry in candidates)
                      CheckboxListTile(
                        title: Text(nomeSchedaPersonaggio(entry.key)),
                        value: selected.contains(sheetTagAt(entry.key)),
                        onChanged: (value) => refresh(() {
                          final tag = sheetTagAt(entry.key);
                          if (value == true) {
                            selected.add(tag);
                          } else {
                            selected.remove(tag);
                          }
                        }),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Annulla'),
              ),
              FilledButton(
                onPressed:
                    selected.isEmpty || int.tryParse(input.text.trim()) == null
                    ? null
                    : () => Navigator.pop(context, true),
                child: const Text('Applica DT'),
              ),
            ],
          ),
        ),
      );
      if (confirmed != true || !mounted) return;
      final dt = int.tryParse(input.text.trim());
      if (dt == null) return;
      final indexes = <int>[];
      setState(() {
        for (final tag in selected) {
          final index = schedePersonaggio.indexWhere(
            (sheet) => '${sheet['sheetTag'] ?? sheet['id']}' == tag,
          );
          if (index < 0) continue;
          schedePersonaggio[index]['difficoltaTiro'] = '$dt';
          schedePersonaggio[index]['realtimeDirtyLocal'] = true;
          schedePersonaggio[index]['realtimeDirtyAt'] = DateTime.now()
              .toIso8601String();
          if (index == schedaCorrente) difficoltaTiroController.text = '$dt';
          indexes.add(index);
        }
      });
      await forzaSalvataggioImmediato(soloLocale: true);
      for (final index in indexes) {
        await _sendRealtimeEditedSharedSheetBack(sheetIndex: index);
      }
      programmaSalvataggio();
    } finally {
      input.dispose();
    }
  }

  Widget masterDashboardNotePanel() {
    return gothicPanel(
      borderColor: primaryColor.withValues(alpha: 0.72),
      padding: const EdgeInsets.all(10),
      child: smallInfoText(
        t(
          'Nota Master: puoi creare un Mostro e poi trasformarlo in Personaggio dalla pagina Scheda se la lore cambia direzione.',
          'Master note: you can create a Monster and later turn it into a Character from the Sheet page if the lore changes direction.',
        ),
      ),
    );
  }

  Widget masterDashboardPartyBoardPanel() {
    final partyIndexes = masterPartyIndexes();
    return gothicPanel(
      borderColor: const Color(0xFF7EE7C8),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.dashboard_customize_outlined,
                color: Color(0xFF7EE7C8),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t('Plancia Master della tavola', 'Table Master board'),
                  style: const TextStyle(
                    color: Color(0xFF7EE7C8),
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          smallInfoText(
            t(
              'Regole rapide: usa INI per l’ordine, i tiri aprono il dado della scheda scelta; gli stati e i dettagli sensibili restano nella plancia del Master.',
              'Quick rules: use INI for order, rolls use the selected sheet; statuses and sensitive details stay on the Master board.',
            ),
          ),
          const SizedBox(height: 12),
          if (partyIndexes.isEmpty)
            smallInfoText(
              t(
                'Aggiungi schede al Party nella sezione qui sotto per popolare la plancia.',
                'Add sheets to the Party below to populate this board.',
              ),
            )
          else if (partyIndexes.length <= 6)
            LayoutBuilder(
              builder: (context, constraints) => Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final index in partyIndexes)
                    SizedBox(
                      width: min(320.0, constraints.maxWidth),
                      child: _masterDashboardPartyBoardCard(index),
                    ),
                ],
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = max(1, (constraints.maxWidth / 330).floor());
                final width =
                    (constraints.maxWidth - 10 * (columns - 1)) / columns;
                return SizedBox(
                  height: min(
                    620.0,
                    max(280.0, MediaQuery.sizeOf(context).height * .55),
                  ),
                  child: ListView.builder(
                    key: sheetScrollKey('master_party_board'),
                    primary: false,
                    addAutomaticKeepAlives: false,
                    // ignore: deprecated_member_use
                    cacheExtent: 100,
                    itemCount: (partyIndexes.length / columns).ceil(),
                    itemBuilder: (context, row) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var column = 0; column < columns; column++) ...[
                            if (column > 0) const SizedBox(width: 10),
                            SizedBox(
                              width: width,
                              child:
                                  row * columns + column < partyIndexes.length
                                  ? _masterDashboardPartyBoardCard(
                                      partyIndexes[row * columns + column],
                                    )
                                  : null,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _masterDashboardPartyBoardCard(int index) {
    final side = sheetSideAt(index);
    final sideColor = side == 'enemy'
        ? Colors.redAccent
        : side == 'neutral'
        ? Colors.orangeAccent
        : Colors.greenAccent;
    Widget pill(String label, int value, Color color) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withValues(alpha: 0.52)),
      ),
      child: Text(
        '$label $value',
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
    return Container(
      key: ValueKey('master_party_card_${sheetTagAt(index)}'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: sideColor.withValues(alpha: 0.65)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              masterPartyAvatar(index, size: 34),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  nomeSchedaPersonaggio(index),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: sideColor,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                'HP ${sheetIntValueAt(index, 'currentHp')}',
                style: const TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              pill(
                'RES',
                sheetIntValueAt(index, 'resilienza'),
                Colors.greenAccent,
              ),
              pill('VOL', sheetIntValueAt(index, 'volonta'), Colors.redAccent),
              pill(
                'MAT',
                sheetIntValueAt(index, 'materia'),
                Colors.lightBlueAccent,
              ),
              pill(
                'OCU',
                sheetIntValueAt(index, 'oculum'),
                oculumStatFormulaColor,
              ),
              pill('VC', sheetRollBonusAt(index, 'vc'), primaryColor),
              pill('CM', sheetRollBonusAt(index, 'cm'), primaryColor),
              pill('INI', sheetRollBonusAt(index, 'iniziativa'), tertiaryColor),
            ],
          ),
          const SizedBox(height: 8),
          masterPartyQuickRolls(index),
        ],
      ),
    );
  }

  Widget masterDashboardPage() {
    final sections =
        <
          ({
            String id,
            String label,
            String description,
            IconData icon,
            String keywords,
            List<Widget Function()> panels,
          })
        >[
          (
            id: 'overview',
            label: t('Regia', 'Overview'),
            description: t(
              'Scheda attiva e comandi rapidi della sessione.',
              'Active sheet and quick session controls.',
            ),
            icon: Icons.dashboard_outlined,
            keywords:
                'regia overview scheda attiva active sheet comandi rapidi controlli titoli fato redistribuisci punti dt difficolta difficoltà assegna cedi trasferisci proprietà schede player',
            panels: [
              masterDashboardActiveSheetPanel,
              masterDashboardQuickControlsPanel,
            ],
          ),
          (
            id: 'combat',
            label: t('Combattimento', 'Combat'),
            description: t(
              'Fight, turni, Reazioni e nemici.',
              'Fights, turns, Reactions and enemies.',
            ),
            icon: Icons.sports_martial_arts,
            keywords:
                'combattimento combat fight turni turns iniziativa initiative azioni reazioni veloci nemici enemies vita hp',
            panels: [
              masterInitiativeTrackerPanel,
              () => masterDashboardEnemiesPanel(compactNote: phoneCompactUi),
            ],
          ),
          (
            id: 'party',
            label: 'Party',
            description: t(
              'Giocatori, schede salvate e schede condivise.',
              'Players, saved sheets and shared sheets.',
            ),
            icon: Icons.groups_outlined,
            keywords:
                'party giocatori players alleati roster schede salvate saved sheets connesse condivise online shared',
            panels: [
              masterDashboardPartyBoardPanel,
              masterDashboardRosterPanel,
              connectedSheetsPanel,
            ],
          ),
          (
            id: 'creatures',
            label: t('Creature', 'Creatures'),
            description: t(
              'Monster Book, creazione schede e guardiani.',
              'Monster Book, sheet creation and guardians.',
            ),
            icon: Icons.auto_stories_outlined,
            keywords:
                'creature creatures mostri monsters monster book bestiario sbloccati scoperti percezione crea scheda quick guardiani pawn',
            panels: [
              masterDashboardQuickSheetPanel,
              pawnGuardiansPanel,
              masterDashboardMonsterBookPanel,
            ],
          ),
          (
            id: 'rewards',
            label: t('Oggetti e premi', 'Items and rewards'),
            description: t(
              'Bottino e catalogo degli oggetti assegnabili.',
              'Loot and the catalogue of items to grant.',
            ),
            icon: Icons.card_giftcard_outlined,
            keywords:
                'oggetti items premi rewards bottino loot drop catalogo equipaggiamenti equipment armi armature scudi materiali regala assegna dona inventario',
            panels: [
              pendingMonsterLootPanel,
              if (haPermessiMaster) () => masterItemGiftPanel(),
            ],
          ),
          (
            id: 'session',
            label: t('Sessione', 'Session'),
            description: t(
              'Connessione, campagna e note del Master.',
              'Connection, campaign and Master notes.',
            ),
            icon: Icons.hub_outlined,
            keywords:
                'sessione session connessione connection online stanza room campagna campaign note appunti storia',
            panels: [
              () => onlineStatusPanel(compatto: true),
              campaignPanel,
              masterDashboardNotePanel,
            ],
          ),
          if (sessionMaterialMasterKey != null)
            (
              id: 'session-material',
              label: t('Materiale sessione', 'Session material'),
              description: t(
                'Materiali da trovare e battaglie preparate.',
                'Discoverable materials and prepared battles.',
              ),
              icon: Icons.inventory_2_outlined,
              keywords:
                  'materiale material minerali minerals cristalli crystals battaglia battle preparazione',
              panels: [sessionMaterialPanel],
            ),
        ];
    final visibleCategory =
        sections.any((section) => section.id == masterCategory)
        ? masterCategory
        : 'overview';
    final terms = masterQuery
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    final matches = sections
        .where(
          (section) => terms.isEmpty
              ? section.id == visibleCategory
              : terms.every(
                  ('${section.label} ${section.keywords}'.toLowerCase())
                      .contains,
                ),
        )
        .toList();
    final builders = <Widget Function()>[
      () => functionAnchor('master_root', sectionTitle('Master')),
      if (canUseFightCreator) fightCreatorPanel,
      () => gothicPanel(
        borderColor: tertiaryColor,
        child: OculumSettingsNavigation(
          key: const ValueKey('master-navigation'),
          keyPrefix: 'master',
          categories: [
            for (final s in sections)
              OculumSettingsCategory(s.id, s.label, s.icon),
          ],
          selected: visibleCategory,
          query: masterQuery,
          english: linguaInglese,
          searchLabel: t('Cerca negli strumenti Master', 'Search Master tools'),
          searchHint: t(
            'Turni, schede, bottino, Monster Book…',
            'Turns, sheets, loot, Monster Book…',
          ),
          onSelect: (id) => setState(() {
            masterCategory = id;
            masterQuery = '';
          }),
          onSearch: (value) => setState(() => masterQuery = value),
        ),
      ),
      if (matches.isEmpty)
        () => gothicPanel(
          child: smallInfoText(
            t(
              'Nessuno strumento trovato. Prova con turni, schede, bottino o campagna.',
              'No tools found. Try turns, sheets, loot or campaign.',
            ),
          ),
        ),
      for (final section in matches) ...[
        () => settingsSectionBanner(
          icon: section.icon,
          title: section.label,
          subtitle: section.description,
          color: tertiaryColor,
        ),
        ...section.panels,
      ],
    ];
    // Lazy panels keep the catalogue and long rosters off the initial build.
    // The navigation stays at the same index while typing, preserving focus.
    return ListView.builder(
      key: sheetScrollKey('master'),
      padding: responsivePagePadding(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: builders.length,
      itemBuilder: (context, index) =>
          RepaintBoundary(child: builders[index]()),
    );
  }

  Widget masterPartyPanel() {
    final partyIndexes = masterPartyIndexes();
    // La pagina Master può avere centinaia di schede: mostrare una card
    // completa per ognuna rendeva costoso ogni setState del Master. La lista
    // virtualizzata "Gestisci schede salvate" resta l'accesso completo.
    final partyPreview = partyIndexes.take(24).toList(growable: false);

    return gothicPanel(
      borderColor: const Color(0xFF7EE7C8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Party',
            style: TextStyle(
              color: Colors.greenAccent,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          masterPartyPowerSummary(),
          smallInfoText(
            t(
              'Il Master può mettere nel party quante schede vuole. Ogni scheda resta salvata nella lista schede, con tag unico e tiri rapidi.',
              'The Master can put as many sheets as needed in the party. Every sheet remains saved in the sheet list, with a unique tag and quick rolls.',
            ),
          ),
          const SizedBox(height: 12),
          if (partyIndexes.isEmpty)
            smallInfoText(
              t(
                'Nessuna scheda nel party Master.',
                'No sheet in the Master party.',
              ),
            )
          else
            Wrap(
              spacing: 10,
              runSpacing: 12,
              children: [
                for (final index in partyPreview) masterPartyHexBadge(index),
              ],
            ),
          if (partyPreview.length < partyIndexes.length) ...[
            const SizedBox(height: 8),
            smallInfoText(
              t(
                'Anteprima party: ${partyPreview.length} di ${partyIndexes.length}. Gestisci tutte le schede nell’elenco virtualizzato qui sotto.',
                'Party preview: ${partyPreview.length} of ${partyIndexes.length}. Manage every sheet in the virtualized list below.',
              ),
              color: Colors.white54,
            ),
          ],
          const SizedBox(height: 16),
          Text(
            t('Schede salvate', 'Saved sheets'),
            style: TextStyle(
              color: primaryColor,
              fontWeight: FontWeight.w900,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 10),
          smallInfoText(
            t(
              'Per evitare rallentamenti con molte schede, l’elenco completo usa “Gestisci schede salvate” nella dashboard Master: conserva ricerca, selezione, apertura e gestione del party senza costruire tutte le card insieme.',
              'To avoid slowdowns with many sheets, the complete list uses “Manage saved sheets” in the Master dashboard: it keeps selection, opening and party management without building every card at once.',
            ),
            color: Colors.white70,
          ),
        ],
      ),
    );
  }

  Widget masterEnemiesPanel() {
    final enemies = masterPartyIndexes()
        .where((index) => sheetSideAt(index) == 'enemy')
        .toList();

    return gothicPanel(
      borderColor: Colors.redAccent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t('Nemici in scena', 'Enemies in scene'),
            style: const TextStyle(
              color: Colors.redAccent,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          smallInfoText(
            t(
              'Le schede segnate nemiche restano modificabili come schede complete, ma in iniziativa e realtime vengono trattate come avversari.',
              'Sheets marked as enemies remain fully editable, but initiative and realtime treat them as opponents.',
            ),
          ),
          const SizedBox(height: 12),
          if (enemies.isEmpty)
            smallInfoText(
              t(
                'Nessun nemico nel party Master.',
                'No enemies in the Master party.',
              ),
            )
          else
            for (final index in enemies)
              gothicPanel(
                borderColor: Colors.redAccent.withValues(alpha: 0.80),
                padding: const EdgeInsets.all(10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    masterPartyAvatar(index, size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            nomeSchedaPersonaggio(index),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          smallInfoText(
                            'VC +${sheetRollBonusAt(index, 'vc')} - CM +${sheetRollBonusAt(index, 'cm')} - INI +${sheetRollBonusAt(index, 'iniziativa')}',
                            color: Colors.redAccent,
                          ),
                          const SizedBox(height: 8),
                          masterPartyQuickRolls(index),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: t('Rimetti alleato', 'Mark ally'),
                      onPressed: () => setSheetSideOverride(index, 'ally'),
                      icon: const Icon(Icons.shield, color: Colors.greenAccent),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget masterPage() {
    return responsivePageList(
      pageKey: 'master',
      maxColumns: 3,
      minColumnWidth: 350,
      fullWidthIndexes: const <int>{0},
      children: [
        functionAnchor('master_root', sectionTitle('Master')),
        if (canUseFightCreator) fightCreatorPanel(),
        if (haPermessiMaster) masterItemGiftPanel(),
        pawnGuardiansPanel(),
        onlineStatusPanel(),
        campaignPanel(),
        masterPartyPanel(),
        masterEnemiesPanel(),
        masterInitiativeTrackerPanel(),
        connectedSheetsPanel(),
        masterDashboardQuickSheetPanel(),
        gothicPanel(
          borderColor: primaryColor,
          child: smallInfoText(
            t(
              'Nota Master: puoi creare un Mostro e poi trasformarlo in Personaggio dalla pagina Scheda se la lore prende una piega inaspettata. Questa app non blocca la narrazione: ti dà strumenti, non catene.',
              'Master note: you can create a Monster and later turn it into a Character from the Sheet page if the lore takes an unexpected turn. This app does not lock the story: it gives you tools, not chains.',
            ),
          ),
        ),
        gothicPanel(
          borderColor: tertiaryColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t('Controlli rapidi', 'Quick controls'),
                style: TextStyle(
                  color: tertiaryColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: controllaTitoliDelFatoAutomatici,
                icon: const Icon(Icons.auto_awesome),
                style: ElevatedButton.styleFrom(
                  backgroundColor: tertiaryColor,
                  foregroundColor: tertiaryColor.computeLuminance() > 0.45
                      ? Colors.black
                      : Colors.white,
                  minimumSize: const Size.fromHeight(48),
                ),
                label: Text(
                  t(
                    'Controlla Titoli del Fato dalle Art',
                    'Check Fate Titles from Arts',
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: randomizzaStatsBilanciate,
                icon: const Icon(Icons.casino),
                style: ElevatedButton.styleFrom(
                  backgroundColor: secondaryColor,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                ),
                label: Text(
                  t(
                    'Redistribuisci punti posseduti',
                    'Redistribute owned points',
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget onlinePage() {
    final canKickRoomMember = modalitaMaster || isMasterHost || sonoCoMaster;
    return responsivePageList(
      pageKey: 'online',
      maxColumns: 2,
      minColumnWidth: 420,
      fullWidthIndexes: const <int>{0, 1},
      children: [
        functionAnchor('online_root', sectionTitle('Online')),
        onlineStatusPanel(),
        realtimeOculumPanel(),
        oculumFriendsPanel(),
        gothicPanel(
          borderColor: tertiaryColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t('Connessione P2P', 'P2P Connection'),
                style: TextStyle(
                  color: tertiaryColor,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              smallInfoText(
                t(
                  'Connettiti ai giocatori nella stessa rete locale (Wi-Fi).',
                  'Connect to players on the same local network (Wi-Fi).',
                ),
              ),
              const SizedBox(height: 14),
              if (!usingInternetRelay &&
                  !isMasterHost &&
                  !isConnectedToMaster) ...[
                LayoutBuilder(
                  builder: (context, constraints) {
                    final stacked = constraints.maxWidth < 460;
                    final buttons = [
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: Colors.black,
                          minimumSize: const Size.fromHeight(44),
                        ),
                        onPressed: startHosting,
                        icon: const Icon(Icons.hub),
                        label: Text(
                          t(
                            'Ospita Sessione (Master)',
                            'Host Session (Master)',
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: secondaryColor,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(44),
                        ),
                        onPressed: startUdpListener,
                        icon: const Icon(Icons.sensors),
                        label: Text(
                          t('Vai Online (Giocatore)', 'Go Online (Player)'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ];

                    if (stacked) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          buttons[0],
                          const SizedBox(height: 8),
                          buttons[1],
                        ],
                      );
                    }

                    return Row(
                      children: [
                        Expanded(child: buttons[0]),
                        const SizedBox(width: 10),
                        Expanded(child: buttons[1]),
                      ],
                    );
                  },
                ),
              ],
              if (!usingInternetRelay && isMasterHost) ...[
                Text(
                  t('Sei il Master (Host).', 'You are the Master (Host).'),
                  style: const TextStyle(
                    color: Colors.greenAccent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: secondaryColor,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: scanForPlayers,
                  icon: const Icon(Icons.search),
                  label: Text(t('Cerca Giocatori', 'Scan for Players')),
                ),
                const SizedBox(height: 10),
                if (availablePlayers.isNotEmpty)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: availablePlayers.map((p) {
                      return Material(
                        color: Colors.transparent,
                        child: ListTile(
                          title: Text(
                            '${p['name'] ?? '???'}',
                            style: const TextStyle(color: Colors.white),
                          ),
                          subtitle: Text(
                            t(
                              'Identificatore locale nascosto',
                              'Local identifier hidden',
                            ),
                            style: const TextStyle(color: Colors.grey),
                          ),
                          trailing: ElevatedButton(
                            onPressed: () => invitePlayer('${p['ip'] ?? ''}'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: tertiaryColor,
                              foregroundColor: Colors.black,
                            ),
                            child: Text(t('Invita', 'Invite')),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                const SizedBox(height: 20),
                if (partyMembri.any((p) => p.containsKey('id'))) ...[
                  Text(
                    t('Giocatori Connessi', 'Connected Players'),
                    style: TextStyle(
                      color: tertiaryColor,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (realtimeIsMasterRole &&
                      realtimeService?.isConnected == true)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: manageRoomBans,
                        icon: const Icon(Icons.shield_outlined),
                        label: Text(t('Gestisci ban', 'Manage bans')),
                      ),
                    ),
                  ...partyMembri.where((p) => p.containsKey('id')).map((p) {
                    final isCoMaster = readBoolValue(p['isCoMaster']);
                    final canToggle =
                        modalitaMaster ||
                        isMasterHost ||
                        (sonoCoMaster && coMasterCanSetCoMaster);
                    final id = '${p['id'] ?? ''}';
                    final name = '${p['nome'] ?? '???'}';
                    return Material(
                      color: Colors.transparent,
                      child: ListTile(
                        title: Text(
                          name,
                          style: const TextStyle(color: Colors.white),
                        ),
                        subtitle: Text(
                          t(
                            'Livello ${p['livello'] ?? 0}',
                            'Level ${p['livello'] ?? 0}',
                          ),
                          style: const TextStyle(color: Colors.grey),
                        ),
                        trailing: Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Switch(
                              value: isCoMaster,
                              activeThumbColor: primaryColor,
                              onChanged: canToggle
                                  ? (val) {
                                      setState(() {
                                        p['isCoMaster'] = val;
                                      });
                                      setCoMasterStatus(id, val);
                                    }
                                  : null,
                            ),
                            if (canKickRoomMember)
                              PopupMenuButton<String>(
                                tooltip: t('Modera utente', 'Moderate user'),
                                onSelected: (action) => requestKickSheet(
                                  targetId: id,
                                  targetName: name,
                                  ban: action == 'ban',
                                ),
                                itemBuilder: (context) => [
                                  PopupMenuItem(
                                    value: 'kick',
                                    child: Text(
                                      t(
                                        'Espelli dalla stanza',
                                        'Kick from room',
                                      ),
                                    ),
                                  ),
                                  if (realtimeIsMasterRole &&
                                      realtimeService?.isConnected == true)
                                    PopupMenuItem(
                                      value: 'ban',
                                      child: Text(
                                        t(
                                          'Banna dalla stanza',
                                          'Ban from room',
                                        ),
                                      ),
                                    ),
                                ],
                                icon: const Icon(
                                  Icons.person_remove,
                                  color: Colors.redAccent,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ],
              if (!usingInternetRelay && isConnectedToMaster) ...[
                Text(
                  t('Connesso al Master.', 'Connected to Master.'),
                  style: const TextStyle(
                    color: Colors.greenAccent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: disconnectFromLocalMaster,
                  icon: const Icon(Icons.close),
                  label: Text(t('Disconnetti', 'Disconnect')),
                ),
              ],
            ],
          ),
        ),
        gothicPanel(
          borderColor: primaryColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t('Relay Internet', 'Internet Relay'),
                style: TextStyle(
                  color: primaryColor,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              smallInfoText(
                t(
                  'Usa un server relay WebSocket pubblico per collegare Master e giocatori anche su reti diverse, rete mobile o hotspot. Il relay inoltra solo i messaggi della sessione.',
                  'Use a public WebSocket relay server to connect the Master and players across different networks, mobile data or hotspots. The relay only forwards session messages.',
                ),
              ),
              const SizedBox(height: 6),
              smallInfoText(
                t(
                  'L\'invito privato non mostra server/IP in chiaro. Per nascondere davvero il tuo IP usa un relay pubblico, non il tuo PC come server diretto.',
                  'The private invite does not show server/IP in plain text. To truly hide your IP, use a public relay instead of your PC as the direct server.',
                ),
                color: tertiaryColor,
              ),
              const SizedBox(height: 12),
              campoTesto(
                label: t('Server Relay', 'Relay Server'),
                controller: relayServerController,
                numero: false,
                helper: t(
                  'Si salva da solo. Puoi anche incollare un invito completo sotto.',
                  'It saves automatically. You can also paste a full invite below.',
                ),
              ),
              const SizedBox(height: 10),
              campoTesto(
                label: t('Codice stanza o invito', 'Room Code or Invite'),
                controller: relayRoomController,
                numero: false,
                helper: t(
                  'Il Master può lasciarlo vuoto per generarne uno.',
                  'The Master can leave this empty to generate one.',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: tertiaryColor,
                        foregroundColor: tertiaryColor.computeLuminance() > 0.45
                            ? Colors.black
                            : Colors.white,
                      ),
                      onPressed: relayConnected || relayConnecting
                          ? null
                          : pasteRelayInviteAndJoin,
                      icon: const Icon(Icons.content_paste_go),
                      label: Text(
                        t('Incolla invito ed entra', 'Paste invite and join'),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: relayAutoReconnect,
                title: Text(
                  t('Riconnessione automatica', 'Auto reconnect'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  t(
                    'Se la rete cade, l\'app riprova da sola.',
                    'If the network drops, the app retries by itself.',
                  ),
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.72)),
                ),
                onChanged: (value) {
                  setState(() => relayAutoReconnect = value);
                  programmaSalvataggio();
                },
              ),
              const SizedBox(height: 8),
              if (relayStatus.isNotEmpty) ...[
                smallInfoText(relayStatus, color: tertiaryColor),
                const SizedBox(height: 10),
              ],
              if (relayConnected && relayLatencyMs > 0) ...[
                smallInfoText(
                  t(
                    'Ping relay: ${relayLatencyMs}ms',
                    'Relay ping: ${relayLatencyMs}ms',
                  ),
                  color: Colors.greenAccent,
                ),
                const SizedBox(height: 10),
              ],
              if (relayRoomCode.isNotEmpty) ...[
                Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        t('Stanza: $relayRoomCode', 'Room: $relayRoomCode'),
                        style: TextStyle(
                          color: primaryColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: t('Copia codice', 'Copy code'),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: relayRoomCode));
                        setState(() {
                          risultato = t(
                            'Codice stanza copiato.',
                            'Room code copied.',
                          );
                        });
                      },
                      icon: Icon(Icons.copy, color: primaryColor),
                    ),
                    if (usingInternetRelay && isMasterHost)
                      IconButton(
                        tooltip: t(
                          'Copia invito privato',
                          'Copy private invite',
                        ),
                        onPressed: copyRelayInvite,
                        icon: Icon(Icons.share, color: tertiaryColor),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.black,
                    ),
                    onPressed: relayConnected || relayConnecting
                        ? null
                        : startInternetRelayAsMaster,
                    icon: const Icon(Icons.cloud),
                    label: Text(t('Crea stanza rapida', 'Create quick room')),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: tertiaryColor,
                      foregroundColor: Colors.black,
                    ),
                    onPressed: relayConnected || relayConnecting
                        ? null
                        : () => joinInternetRelayAsPlayer(),
                    icon: const Icon(Icons.login),
                    label: Text(t('Entra con codice', 'Join by Code')),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: secondaryColor,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: relayConnected || relayConnecting
                        ? null
                        : waitForInternetInvite,
                    icon: const Icon(Icons.notifications_active),
                    label: Text(t('Attendi invito', 'Wait Invite')),
                  ),
                  if (relayConnected)
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: disconnectInternetRelay,
                      icon: const Icon(Icons.close),
                      label: Text(t('Disconnetti relay', 'Disconnect Relay')),
                    ),
                ],
              ),
              if (usingInternetRelay && isMasterHost) ...[
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: secondaryColor,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: refreshInternetPlayers,
                        icon: const Icon(Icons.person_search),
                        label: Text(
                          t(
                            'Cerca giocatori invitabili',
                            'Find Invitable Players',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (internetAvailablePlayers.isEmpty)
                  smallInfoText(
                    t(
                      'I giocatori devono premere "Attendi invito" sullo stesso relay.',
                      'Players must press "Wait Invite" on the same relay.',
                    ),
                  )
                else
                  ...internetAvailablePlayers.map((p) {
                    final id = '${p['id'] ?? ''}';
                    return Material(
                      color: Colors.transparent,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${p['name'] ?? '???'}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Text(
                          id,
                          style: const TextStyle(color: Colors.grey),
                        ),
                        trailing: ElevatedButton(
                          onPressed: id.isEmpty
                              ? null
                              : () => inviteInternetPlayer(id),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: tertiaryColor,
                            foregroundColor: Colors.black,
                          ),
                          child: Text(t('Invita', 'Invite')),
                        ),
                      ),
                    );
                  }),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // =====================================================
  // ARTI / SKILL / TITOLI DEL FATO
  // =====================================================

  Future<OculumSkillUseDialogResult?> mostraDialogUsoOculumSkillArt({
    required CharacterArt art,
    required ArtSkill skill,
    required int targetLevel,
    required String costResource,
    _IllnessChoice? illness,
  }) async {
    if (skillOculumUseDialogOpen || !mounted) return null;
    if (skill.oculumMinimoPerLivello(targetLevel) ==
            skill.oculumMassimoPerLivello(targetLevel) &&
        oculumSkillStatStealAmount(skill.testoEvoluzione(targetLevel)) > 0) {
      return askFixedStatTheftTargets(
        skill,
        targetLevel,
        illness: illness,
        resource: costResource,
      );
    }
    final normalizedResource = oculumNormalizeArtSkillCostResource(
      costResource,
    );
    final resourceLabel = oculumArtSkillCostResourceLabel(
      normalizedResource,
      english: linguaInglese,
    );
    final initialMinimum = skill.oculumMinimoPerLivello(targetLevel);
    final initialMaximum = skill.oculumMassimoPerLivello(targetLevel);
    final minimumController = TextEditingController(text: '$initialMinimum');
    final maximumController = TextEditingController(text: '$initialMaximum');
    final selectedController = TextEditingController(text: '$initialMinimum');
    final confirmationGuard = OculumSingleConfirmationGuard();
    skillOculumUseDialogOpen = true;
    try {
      return await oculumShowDialogUntilClosed<OculumSkillUseDialogResult>(
        context: context,
        barrierDismissible: true,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setLocalState) => AnimatedBuilder(
            animation: illness != null
                ? Listenable.merge([currentOculumController, folliaController])
                : normalizedResource == 'oculum'
                ? currentOculumController
                : currentStatController(normalizedResource),
            builder: (context, _) {
              final minimum =
                  oculumParseSkillUseAmount(minimumController.text) ?? 0;
              final maximum =
                  oculumParseSkillUseAmount(maximumController.text) ?? 0;
              final selected = oculumParseSkillUseAmount(
                selectedController.text,
              );
              final available = artSkillCostResourceAvailable(
                normalizedResource,
              );
              final investment = illness == null
                  ? const <String, int>{}
                  : normalizedArtSkillPayments({
                      normalizedResource: selected ?? 0,
                    });
              final debit = illness?.debit(investment);
              final charged = normalizedResource == 'oculum' && debit != null
                  ? debit['oculum'] ?? 0
                  : selected ?? 0;
              final limits = OculumSkillUseLimits(
                minimum: minimum,
                maximum: maximum,
                available: illness == null
                    ? available
                    : _illnessCeiling(normalizedResource, available),
              );
              final limitsChanged =
                  minimum != initialMinimum || maximum != initialMaximum;
              final maximumArtLevel = artMaxLevel(art);
              final nextInitial = targetLevel < maximumArtLevel
                  ? skill.oculumMassimoInizialePerLivello(targetLevel + 1)
                  : 0;
              final masteryLimit =
                  !skill.aumentoMassimoOculumAttivo(targetLevel)
                  ? maximum
                  : limitsChanged
                  ? max(maximum, nextInitial > 0 ? nextInitial : maximum + 10)
                  : oculumArtSkillMasteryGrowthLimit(
                      skill,
                      targetLevel,
                      maxLevel: maximumArtLevel,
                    );
              final preview = OculumSkillMasteryPreview(
                minimum: minimum,
                currentMaximum: maximum,
                growthLimit: masteryLimit,
                selected: selected,
                validSelection: limits.accepts(selected),
              );
              final maxPreview = OculumSkillMasteryPreview(
                minimum: minimum,
                currentMaximum: maximum,
                growthLimit: masteryLimit,
                selected: limits.effectiveMaximum,
                validSelection: limits.accepts(limits.effectiveMaximum),
              );
              String validation = '';
              if (!limits.configurationValid) {
                validation = t(
                  'Il massimo deve essere almeno pari al minimo.',
                  'Maximum must be at least the minimum.',
                );
              } else if (!limits.hasEnoughOculum) {
                validation = t(
                  '$resourceLabel insufficiente: servono almeno $minimum punti.',
                  'Not enough $resourceLabel: at least $minimum points are required.',
                );
              } else if (selected == null) {
                validation = t(
                  'Inserisci un numero intero valido.',
                  'Enter a valid integer.',
                );
              } else if (!limits.accepts(selected)) {
                validation = t(
                  'Seleziona un valore fra $minimum e ${limits.effectiveMaximum}.',
                  'Select a value between $minimum and ${limits.effectiveMaximum}.',
                );
              } else if (illness != null && !_illnessBalancesCover(debit)) {
                validation = t(
                  'Risorse insufficienti per il pagamento scelto.',
                  'Insufficient resources for the selected payment.',
                );
              }
              final canConfirm =
                  validation.isEmpty && !confirmationGuard.started;

              void refresh() => setLocalState(() {});

              void changeSelected(int delta) {
                if (limits.effectiveMaximum < limits.safeMinimum) return;
                final base = selected ?? limits.safeMinimum;
                final next = (base + delta)
                    .clamp(limits.safeMinimum, limits.effectiveMaximum)
                    .toInt();
                selectedController.text = '$next';
                selectedController.selection = TextSelection.collapsed(
                  offset: selectedController.text.length,
                );
                refresh();
              }

              void useMaximum() {
                if (limits.effectiveMaximum < limits.safeMinimum) return;
                selectedController.text = '${limits.effectiveMaximum}';
                selectedController.selection = TextSelection.collapsed(
                  offset: selectedController.text.length,
                );
                refresh();
              }

              Widget limitField({
                required TextEditingController controller,
                required String label,
              }) {
                return Expanded(
                  child: TextField(
                    controller: controller,
                    enabled: !confirmationGuard.started,
                    keyboardType: TextInputType.number,
                    inputFormatters: oculumNonNegativeIntegerFormatters,
                    decoration: fieldDecoration(label),
                    onChanged: (_) => refresh(),
                  ),
                );
              }

              return AlertDialog(
                backgroundColor: backgroundMidColor,
                title: Text(
                  '${skill.nome.trim().isEmpty ? t('Skill', 'Skill') : skill.nome.trim()} '
                  '— ${t('livello', 'level')} ${artLevelRoman(targetLevel)}',
                ),
                content: SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          art.nome,
                          style: TextStyle(
                            color: tertiaryColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${t('Risorsa disponibile', 'Available resource')} '
                          '($resourceLabel): $available',
                        ),
                        if (limits.unlimited)
                          Text(
                            t(
                              '0/0: nessun limite, puoi spendere fino a ${limits.effectiveMaximum} $resourceLabel.',
                              '0/0: no limit, you can spend up to ${limits.effectiveMaximum} $resourceLabel.',
                            ),
                            style: TextStyle(color: tertiaryColor),
                          ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            limitField(
                              controller: minimumController,
                              label: t(
                                '$resourceLabel minimo',
                                'Minimum $resourceLabel',
                              ),
                            ),
                            const SizedBox(width: 8),
                            limitField(
                              controller: maximumController,
                              label: t(
                                '$resourceLabel massimo attuale',
                                'Current maximum $resourceLabel',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            IconButton(
                              onPressed: selected != null && selected > minimum
                                  ? () => changeSelected(-1)
                                  : null,
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                            Expanded(
                              child: TextField(
                                controller: selectedController,
                                enabled: !confirmationGuard.started,
                                keyboardType: TextInputType.number,
                                inputFormatters:
                                    oculumNonNegativeIntegerFormatters,
                                textAlign: TextAlign.center,
                                decoration:
                                    fieldDecoration(
                                      t(
                                        '$resourceLabel da spendere',
                                        '$resourceLabel to spend',
                                      ),
                                    ).copyWith(
                                      suffixIcon: TextButton(
                                        onPressed:
                                            limits.effectiveMaximum >=
                                                limits.safeMinimum
                                            ? useMaximum
                                            : null,
                                        child: const Text('MAX'),
                                      ),
                                    ),
                                onChanged: (_) => refresh(),
                              ),
                            ),
                            IconButton(
                              onPressed:
                                  selected != null &&
                                      selected < limits.effectiveMaximum
                                  ? () => changeSelected(1)
                                  : null,
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                          ],
                        ),
                        if (illness != null)
                          _illnessControl(
                            illness,
                            investment,
                            setLocalState,
                            canRaiseOculum:
                                normalizedResource
                                    .split('+')
                                    .contains('oculum') &&
                                limits.effectiveMaximum >= _oculumPerMadness,
                          ),
                        Text(
                          'MAX: +${maxPreview.appliedIncrease} ${t('Maestria', 'Mastery')}',
                          style: TextStyle(
                            color: maxPreview.appliedIncrease == 2
                                ? tertiaryColor
                                : Colors.grey.shade300,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${t('Risorsa rimanente', 'Remaining resource')} '
                          '($resourceLabel): '
                          '${max(0, available - charged)}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '${t('Aumento Maestria previsto', 'Expected Mastery increase')}: '
                          '+${preview.appliedIncrease}',
                        ),
                        Text(
                          '${t('Nuovo massimo previsto', 'Expected new maximum')}: '
                          '${preview.newMaximum}',
                        ),
                        Text(
                          '${t('Limite Maestria', 'Mastery limit')}: $masteryLimit',
                        ),
                        if (preview.reached)
                          Text(
                            t(
                              'Massimale di Maestria raggiunto',
                              'Mastery maximum reached',
                            ),
                            style: TextStyle(
                              color: tertiaryColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        if (validation.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            validation,
                            style: const TextStyle(color: Colors.redAccent),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: confirmationGuard.started
                        ? null
                        : () => Navigator.pop(dialogContext),
                    child: Text(t('Annulla', 'Cancel')),
                  ),
                  ElevatedButton.icon(
                    onPressed: canConfirm
                        ? () {
                            if (!confirmationGuard.tryStart()) return;
                            Navigator.pop(
                              dialogContext,
                              OculumSkillUseDialogResult(
                                selected: selected!,
                                minimum: minimum,
                                maximum: maximum,
                                limitsChanged: limitsChanged,
                              ),
                            );
                          }
                        : null,
                    icon: const Icon(Icons.play_arrow),
                    label: Text(t('Attiva e spendi', 'Activate and spend')),
                  ),
                ],
              );
            },
          ),
        ),
      );
    } finally {
      skillOculumUseDialogOpen = false;
      minimumController.dispose();
      maximumController.dispose();
      selectedController.dispose();
    }
  }

  Future<void> impostaLivelloSkillArt({
    required int artIndex,
    required int skillIndex,
    required int nuovoLivello,
    bool riutilizza = false,
    bool Function(int)? grimoirePage,
    ValueChanged<int>? onIllnessInvestment,
  }) async {
    if (artIndex < 0 || artIndex >= arti.length) return;
    if (skillIndex < 0 || skillIndex >= arti[artIndex].skills.length) return;
    final art = arti[artIndex];
    final skill = arti[artIndex].skills[skillIndex];
    if (art.skills.any((s) => s.nome == 'Armatura sottopelle') &&
        skill.nome == 'Armatura sottopelle') {
      risultato =
          'Armatura sottopelle è automatica: ${spineArmorPreset().isEmpty ? 'richiede livello 2' : spineArmorPreset()}. Nessun costo o attivazione.';
      aggiungiLog(risultato);
      notifyDiceResultChanged();
      return;
    }
    final borrowed = !art.inUso && grimoirePage != null;
    bool available() => grimoirePage?.call(nuovoLivello) ?? art.inUso;
    if (nuovoLivello > 0 && !available()) {
      risultato =
          'Art incorporata non in uso: selezionala prima di usare le Skill.';
      aggiungiLog(risultato);
      notifyDiceResultChanged();
      return;
    }
    if (nuovoLivello > 0 && !monsterLootArtCanUse(art)) {
      risultato =
          'Skill del drop bloccata: equipaggia l’oggetto e raggiungi il suo grado richiesto.';
      aggiungiLog(risultato);
      notifyDiceResultChanged();
      return;
    }
    final livelloPrecedente = skill.livello;
    final spineOculumBefore = oculumTotale();
    final livelloNuovo = nuovoLivello.clamp(0, artMaxLevel(art)).toInt();
    final activating =
        borrowed ||
        livelloNuovo > livelloPrecedente ||
        (livelloNuovo > 0 &&
            ((riutilizza && livelloNuovo == livelloPrecedente) ||
                (livelloNuovo < livelloPrecedente &&
                    const {'emblem', 'defiled'}.contains(art.riteKind))) &&
            !skill
                .tipoPerLivello(livelloNuovo)
                .toLowerCase()
                .contains('passiv'));
    if (livelloNuovo == livelloPrecedente && !activating) return;
    if (activating) {
      if (!allowImbrytoadSpitDeclaration(
        skill.effettiEvoluzione(livelloNuovo),
      )) {
        return;
      }
      if (!progressionRequirementsMet(
        skill.unlockRequirementsPerLevel[livelloNuovo - 1],
      )) {
        aggiungiLog(
          '${skill.nome}: requisiti non raggiunti — ${oculumSkillRequirementDescription(skill.unlockRequirementsPerLevel[livelloNuovo - 1])}',
        );
        return;
      }
      final required = int.tryParse(
        RegExp(
              r'Richiede livello\s+(\d+)',
              caseSensitive: false,
            ).firstMatch(skill.testoEvoluzione(livelloNuovo))?.group(1) ??
            '',
      );
      final monsterLevel = leggiNumero(livelloController);
      if (required != null && monsterLevel < required) {
        risultato = t(
          'Peculiarità mostro bloccata: ${skill.nome} richiede livello $required, la creatura è livello $monsterLevel.',
          'Monster trait locked: ${skill.nome} requires level $required, the creature is level $monsterLevel.',
        );
        aggiungiLog(risultato);
        notifyDiceResultChanged();
        return;
      }
    }
    final structuredCooldown = livelloNuovo > 0
        ? skill.cooldownPerLivello[livelloNuovo - 1]
        : null;
    if (oculumRecognizedArtKind(art) == 'emblem' &&
        structuredCooldown != null &&
        structuredCooldown.amount == 0) {
      structuredCooldown.amount = 1;
    }
    if (activating && structuredCooldown != null && !structuredCooldown.ready) {
      risultato =
          '${t('Skill Art in cooldown', 'Art Skill on cooldown')}: '
          '${structuredCooldown.remaining} ${structuredCooldown.unit}.';
      aggiungiLog(risultato);
      notifyDiceResultChanged();
      return;
    }
    final activationCost = oculumRecognizedArtKind(art) == 'emblem'
        ? 0
        : artUseCost(
            oculumArtSkillLevelChangeCost(
              previousLevel: riutilizza || borrowed ? 0 : livelloPrecedente,
              nextLevel: livelloNuovo,
            ),
          );
    final costResource = livelloNuovo > 0
        ? effectiveArtCostResource(art, skill, livelloNuovo)
        : 'nessuna';
    final hasStatCost = costResource != 'nessuna';
    final illness = activating ? _illnessChoice(art) : null;
    final costResourceLabel = oculumArtSkillCostResourceLabel(
      costResource,
      english: linguaInglese,
    );
    final openEraAttiva = art.openAttiva && artOpenSbloccata(art);

    if (art.hasIntegrity && art.sbloccata && activationCost > 0) {
      ensureArtIntegrityValue(artIndex);
      if (!oculumArtCanActivate(art.integritaCorrente, cost: activationCost)) {
        risultato = t(
          'Art bloccata: servono $activationCost punti integrità per portare ${skill.nome} al livello ${artLevelRoman(livelloNuovo)}; ne restano ${art.integritaCorrente}.',
          'Art locked: $activationCost integrity points are required to bring ${skill.nome} to level ${artLevelRoman(livelloNuovo)}; ${art.integritaCorrente} remain.',
        );
        aggiungiLog(risultato);
        notifyDiceResultChanged();
        return;
      }
    }

    if (activating &&
        skill
            .effettiEvoluzione(livelloNuovo)
            .any(
              (e) =>
                  (e.enabled && oculumIsSonoreyeBellEffect(e.id)) ||
                  const {
                    'rabbit_hat',
                    'plasma_matter_recharge',
                    'mask_serious_punch',
                    'mask_blue_volley',
                    'mask_angelic_arrows',
                    'mask_solar_arrows',
                    'mask_shadow_form',
                    'mask_shadow_teleport',
                    oculumGoblinGuardianKind,
                    oculumMutantRatSummon,
                    _posteaPack,
                    oculumGoblinVanishEffect,
                    oculumGoblinRegalStrikeEffect,
                    oculumBunnysHealSkill,
                    'guardian_golden_mace',
                    'sand_tail_attack',
                    'sand_tail_parry',
                    'armadillo_roll_up',
                    'armadillo_uncurl',
                    'armadillo_closed_required',
                    'feralis_fury',
                    'monk_ki',
                    'monk_seal',
                    'bone_four_slash',
                    'ogor_restore',
                    'deadly_empowered',
                    'deadly_regen',
                    'deadly_weapon',
                    'evergreen_leaves',
                    'evergreen_dodge',
                    'gran_leave',
                    'gran_cannon',
                    'gran_unstun',
                    'laer_sword',
                    'laer_twist',
                    'puppet_attack_bonus',
                  }.contains(e.target),
            )) {
      final used = await useConfiguredAbility(
        source: '${art.nome} / ${skill.nome}',
        effects: skill.effettiEvoluzione(livelloNuovo),
        illness: illness,
        onPaid: illness == null
            ? null
            : (debit) => onIllnessInvestment?.call(
                (debit['oculum'] ?? 0) + _oculumPerMadness * illness.states,
              ),
        cost: OculumSkillCost(
          resource: costResource,
          amountExpression: '${skill.oculumMinimoPerLivello(livelloNuovo)}',
          minimum: skill.oculumMinimoPerLivello(livelloNuovo),
          maximum: skill.oculumMassimoPerLivello(livelloNuovo),
          variable:
              skill.oculumMinimoPerLivello(livelloNuovo) !=
              skill.oculumMassimoPerLivello(livelloNuovo),
          additionalCosts: skill.additionalCostsPerLevel[livelloNuovo - 1],
        ),
        cooldown: structuredCooldown,
        turnResourceOverride:
            skill
                .effettiEvoluzione(livelloNuovo)
                .any(
                  (effect) =>
                      effect.enabled &&
                      const {
                        oculumGoblinGuardianKind,
                        oculumMutantRatSummon,
                        _posteaPack,
                      }.contains(effect.target),
                )
            ? 'azione'
            : null,
        valid: () =>
            arti.contains(art) &&
            available() &&
            skill.livello == livelloPrecedente,
      );
      if (!used || !mounted) return;
      if (!borrowed) skill.livello = livelloNuovo;
      for (final cd in skill.cooldownPerLivello) {
        cd.remaining = structuredCooldown?.remaining ?? 4;
      }
      if (art.hasIntegrity && art.sbloccata) {
        consumeArtIntegrityAndResolveDebuff(
          artIndex,
          activationCost,
          skillLevel: livelloNuovo.clamp(1, 3),
        );
      }
      programmaSalvataggio();
      setState(() {});
      return;
    }
    var rockSlimeBlock = false;
    if (activating &&
        skill.nome == 'Palla di Roccia Slime' &&
        livelloNuovo >= 2) {
      final selectedBlock = await oculumShowDialogUntilClosed<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            '${skill.nome} — ${t('scegli la forma', 'choose the form')}',
          ),
          content: Text(
            t(
              'Scegli un solo effetto: attacco oppure blocco indurito con Vita propria. Il costo Oculum viene scelto nella conferma successiva.',
              'Choose one effect: attack or hardened block with its own HP. Choose the Oculum investment in the next confirmation.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(t('Annulla', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(t('Attacco', 'Attack')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(t('Blocco', 'Block')),
            ),
          ],
        ),
      );
      if (!mounted || selectedBlock == null) return;
      rockSlimeBlock = selectedBlock;
    }
    OculumSkillUseDialogResult? resourceUse;
    Map<String, int>? tearPayment;
    if (activating &&
        (skill.additionalCostsPerLevel[livelloNuovo - 1].isNotEmpty ||
            costResource == 'obser' &&
                skill
                    .effettiEvoluzione(livelloNuovo)
                    .any((e) => e.id.startsWith('tear_')))) {
      final minimum = skill.oculumMinimoPerLivello(livelloNuovo);
      final maximum = skill.oculumMassimoPerLivello(livelloNuovo);
      final paid = await useConfiguredAbility(
        source: '${art.nome} / ${skill.nome}',
        effects: skill.effettiEvoluzione(livelloNuovo),
        illness: illness,
        cost: OculumSkillCost(
          resource: costResource,
          additionalCosts: skill.additionalCostsPerLevel[livelloNuovo - 1],
          amountExpression: '$minimum',
          minimum: minimum,
          maximum: maximum,
          variable: minimum != maximum,
        ),
        cooldown: structuredCooldown,
        paymentOnly: true,
        // Postpone payment until the same target and integrity guards used
        // by single-resource Skill activations have passed.
        commitPayment: illness == null
            ? null
            : (resources) {
                tearPayment = resources;
                return true;
              },
        onPaid: illness == null ? (resources) => tearPayment = resources : null,
        valid: () =>
            arti.contains(art) &&
            art.skills.contains(skill) &&
            skill.livello == livelloPrecedente &&
            available() &&
            (!art.hasIntegrity ||
                !art.sbloccata ||
                oculumArtCanActivate(
                  art.integritaCorrente,
                  cost: activationCost,
                )),
      );
      if (!paid || !mounted) return;
      resourceUse = OculumSkillUseDialogResult(
        selected: tearPayment!.values.fold(0, (a, b) => a + b),
        minimum: minimum,
        maximum: maximum,
        limitsChanged: false,
      );
    }

    OculumSkillMasteryPreview? masteryPreview;
    var masteryLimit = 0;
    var learningTitleCreated = false;
    if (activating &&
        !hasStatCost &&
        (illness == null || tearPayment == null) &&
        skill
            .effettiEvoluzione(livelloNuovo)
            .any(
              (effect) =>
                  effect.enabled &&
                  (effect.diceExpression.trim().isNotEmpty ||
                      RegExp(r'\b\d*\s*[dD]\s*\d+\b').hasMatch(
                        '${effect.valueExpression} ${effect.duration}',
                      )),
            )) {
      if (skillOculumUseDialogOpen) return;
      skillOculumUseDialogOpen = true;
      final freeConfirmationGuard = OculumSingleConfirmationGuard();
      bool? confirmed;
      try {
        confirmed = await oculumShowDialogUntilClosed<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: backgroundMidColor,
            title: Text('${art.nome} / ${skill.nome}'),
            content: Text(
              'Conferma l’attivazione. Gli effetti con dadi vengono tirati una sola volta.\n${skill.effettiEvoluzione(livelloNuovo).where((e) => e.enabled).map(oculumStructuredEffectDescription).join('\n')}',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  if (freeConfirmationGuard.tryStart()) {
                    Navigator.pop(ctx, false);
                  }
                },
                child: Text(t('Annulla', 'Cancel')),
              ),
              ElevatedButton(
                onPressed: () {
                  if (freeConfirmationGuard.tryStart()) {
                    Navigator.pop(ctx, true);
                  }
                },
                child: Text(t('Conferma', 'Confirm')),
              ),
            ],
          ),
        );
      } finally {
        skillOculumUseDialogOpen = false;
      }
      if (confirmed != true ||
          !mounted ||
          artIndex >= arti.length ||
          !identical(arti[artIndex], art) ||
          !art.skills.contains(skill) ||
          skill.livello != livelloPrecedente ||
          !available()) {
        return;
      }
    }
    if (activationCost > 0 && hasStatCost && tearPayment == null) {
      resourceUse = await mostraDialogUsoOculumSkillArt(
        art: art,
        skill: skill,
        targetLevel: livelloNuovo,
        costResource: costResource,
        illness: illness,
      );
      if (resourceUse == null || !mounted) return;
      if (artIndex >= arti.length ||
          skillIndex >= arti[artIndex].skills.length ||
          !identical(arti[artIndex], art) ||
          !identical(arti[artIndex].skills[skillIndex], skill) ||
          skill.livello != livelloPrecedente) {
        return;
      }
      if (art.hasIntegrity && art.sbloccata) {
        ensureArtIntegrityValue(artIndex);
        if (!oculumArtCanActivate(
          art.integritaCorrente,
          cost: activationCost,
        )) {
          risultato = t(
            'Art bloccata: l’integrità è cambiata prima della conferma.',
            'Art locked: integrity changed before confirmation.',
          );
          aggiungiLog(risultato);
          notifyDiceResultChanged();
          return;
        }
      }
      final liveLimits = OculumSkillUseLimits(
        minimum: resourceUse.minimum,
        maximum: resourceUse.maximum,
        available: illness == null
            ? artSkillCostResourceAvailable(costResource)
            : _illnessCeiling(
                costResource,
                artSkillCostResourceAvailable(costResource),
              ),
      );
      if (!liveLimits.accepts(resourceUse.selected)) {
        risultato = t(
          'Attivazione annullata: $costResourceLabel disponibile o limiti cambiati.',
          'Activation cancelled: available $costResourceLabel or limits changed.',
        );
        aggiungiLog(risultato);
        notifyDiceResultChanged();
        return;
      }
      final maximumArtLevel = artMaxLevel(art);
      final nextInitial = livelloNuovo < maximumArtLevel
          ? skill.oculumMassimoInizialePerLivello(livelloNuovo + 1)
          : 0;
      masteryLimit = !skill.aumentoMassimoOculumAttivo(livelloNuovo)
          ? resourceUse.maximum
          : resourceUse.limitsChanged
          ? max(
              resourceUse.maximum,
              nextInitial > 0 ? nextInitial : resourceUse.maximum + 10,
            )
          : oculumArtSkillMasteryGrowthLimit(
              skill,
              livelloNuovo,
              maxLevel: maximumArtLevel,
            );
      masteryPreview = OculumSkillMasteryPreview(
        minimum: resourceUse.minimum,
        currentMaximum: resourceUse.maximum,
        growthLimit: masteryLimit,
        selected: resourceUse.selected,
        validSelection: liveLimits.accepts(resourceUse.selected),
      );
    }

    if (grimoirePage != null && tearPayment == null && !available()) return;
    if (activating && _eivaAim != null) {
      final opponentsOnly = skill
          .effettiEvoluzione(livelloNuovo)
          .any(
            (effect) => effect.enabled && effect.id == oculumAnymareapEffect,
          );
      final team = combatScoutSide(sheetTagAt(schedaCorrente));
      if (!_eivaAimValid(
        _eivaAim,
        candidates: onlineAttackTokens().where(
          (token) => !opponentsOnly || _attackTokenIsOpponent(token, team),
        ),
      )) {
        return;
      }
    }
    if (activating &&
        !allowImbrytoadSpitDeclaration(skill.effettiEvoluzione(livelloNuovo))) {
      return;
    }
    final availableBefore = artSkillCostResourceAvailable(costResource);
    final requestedResourceSpend = resourceUse?.selected ?? 0;
    var resourceSpent = tearPayment?.values.fold<int>(0, (a, b) => a + b) ?? 0;
    String? fatigueMessage;
    String? paidLabel;
    if (resourceUse != null) {
      if (illness != null) {
        final investment =
            tearPayment ??
            normalizedArtSkillPayments({costResource: requestedResourceSpend});
        final debit = illness.debit(investment);
        if (debit == null ||
            artIndex >= arti.length ||
            !identical(arti[artIndex], art) ||
            skillIndex >= art.skills.length ||
            !identical(art.skills[skillIndex], skill) ||
            skill.livello != livelloPrecedente ||
            (structuredCooldown != null && !structuredCooldown.ready) ||
            (art.hasIntegrity &&
                !oculumArtCanActivate(
                  art.integritaCorrente,
                  cost: activationCost,
                )) ||
            !spendArtSkillPayments(debit)) {
          aggiungiLog(
            t(
              'Pagamento annullato. Verifica Skill, risorse e Follia.',
              'Payment cancelled. Check Skill, resources and Madness.',
            ),
          );
          return;
        }
        // Keep the nominal investment for every target/effect. Never count
        // both the substituted Oculum and the voluntary states as fuel.
        tearPayment = investment;
        onIllnessInvestment?.call(investment['oculum'] ?? 0);
        resourceSpent = requestedResourceSpend;
        paidLabel = _illnessReceipt(debit);
        final spent = debit['oculum'] ?? 0;
        if (spent > 0 &&
            costResource == 'oculum' &&
            oculumShouldApplyHalfResourceFatigue(
              before: availableBefore,
              after: availableBefore - spent,
              maximum: oculumMassimo(),
            )) {
          fatigueMessage = modificaCenereControllata(1);
        }
      }
      if (resourceUse.limitsChanged) {
        skill.impostaLimitiOculumPerLivello(
          livelloNuovo,
          minimo: resourceUse.minimum,
          massimo: resourceUse.maximum,
        );
      }
      if (masteryPreview != null && masteryPreview.appliedIncrease > 0) {
        skill.oculumMassimiPerLivello[livelloNuovo - 1] =
            masteryPreview.newMaximum;
      }
      final nextLearningLevel = livelloNuovo + 1;
      final nextLearningThreshold = livelloNuovo < artMaxLevel(art)
          ? max(
              skill.oculumMassimoInizialePerLivello(nextLearningLevel),
              skill.oculumMassimoPerLivello(nextLearningLevel),
            )
          : 0;
      if (nextLearningThreshold > 0 &&
          skill.oculumMassimoPerLivello(livelloNuovo) >=
              nextLearningThreshold) {
        learningTitleCreated = creaTitoloApprendimentoAutomatico(
          chiaveSistema:
              'learning_title_art_${artIndex}_skill_${skillIndex}_level_$livelloNuovo',
          skillName: '${art.nome} / ${skill.nome}',
          formName:
              '${skill.nome.trim().isEmpty ? t('Skill', 'Skill') : skill.nome.trim()} ${artLevelRoman(nextLearningLevel)}',
        );
      }
      if (requestedResourceSpend > 0 && tearPayment == null) {
        resourceSpent = spendArtSkillCostResource(
          costResource,
          requestedResourceSpend,
        );
        if (resourceSpent != requestedResourceSpend) {
          risultato = t(
            'Attivazione annullata: $costResourceLabel non piu sufficiente.',
            'Activation cancelled: $costResourceLabel is no longer sufficient.',
          );
          aggiungiLog(risultato);
          notifyDiceResultChanged();
          return;
        }
        if (costResource == 'oculum' &&
            oculumShouldApplyHalfResourceFatigue(
              before: availableBefore,
              after: availableBefore - resourceSpent,
              maximum: oculumMassimo(),
            )) {
          fatigueMessage = modificaCenereControllata(1);
        }
      }
    }

    if (skill.nome.trim().toLowerCase() == 'richiamo dei servitori' &&
        schedaCorrente >= 0 &&
        schedaCorrente < schedePersonaggio.length) {
      final sheet = schedePersonaggio[schedaCorrente];
      sheet['necromancerRaiseDeadLevel'] = livelloNuovo;
      sheet['necromancerRaiseDeadOculum'] =
          resourceUse?.selected ??
          skill.oculumMinimoPerLivello(livelloNuovo).clamp(0, 999);
    }

    // A borrowed page spends the original Skill's resources, mastery,
    // integrity and cooldown. Its Art stays incorporated at the old level.
    if (!borrowed) skill.livello = livelloNuovo;
    if (!borrowed &&
        artIndex == 0 &&
        skillIndex >= 0 &&
        skillIndex < 3 &&
        livelloNuovo >= skillIndex + 1 &&
        fateArtSlotMilestones.add(skillIndex)) {
      aggiungiLog(
        '[SLOT TITOLO DEL FATO] Ottenuto dalla forma ${skillIndex + 1} della skill ${skillIndex + 1} della Prima Art.',
      );
    }
    if (!borrowed) {
      skill.activeTurnsRemaining =
          livelloNuovo > 0 &&
              !skill
                  .tipoPerLivello(livelloNuovo)
                  .toLowerCase()
                  .contains('passiv')
          ? 6
          : 0;
    }
    final statiOculumAttivati = activating
        ? applicaStatiOculumDaTestoSkill(
            skill.toJson().toString(),
            source: '${art.nome} / ${skill.nome}',
          )
        : const <String>[];
    if (livelloNuovo == 0 && livelloPrecedente > 0) {
      removeActiveStructuredEffectsForSourcePrefix(
        '${art.nome} / ${skill.nome}',
      );
    }
    if (activating) {
      structuredCooldown?.activate();
    }

    final dtDebuff = art.sbloccata && activationCost > 0
        ? consumeArtIntegrityAndResolveDebuff(
            artIndex,
            activationCost,
            skillLevel: livelloNuovo.clamp(1, 3),
          )
        : 0;

    if (!borrowed && art.sbloccata) {
      applicaBonusArtSkillAttuali(skill, livelloNuovo - livelloPrecedente);
      rimarginaHpDaAumentoResilienza(
        artSkillQuickResilienzaBonusAtLevel(skill, livelloNuovo) -
            artSkillQuickResilienzaBonusAtLevel(skill, livelloPrecedente),
      );
    }

    if (!borrowed && !artOpenSbloccata(art)) {
      if (art.sbloccata && openEraAttiva) {
        rimarginaHpDaAumentoResilienza(-artOpenQuickResilienzaBonus(art));
      }
      art.openAttiva = false;
    }

    paidLabel ??= '$costResourceLabel -$resourceSpent';
    risultato = livelloNuovo > 0
        ? t(
            activationCost > 0
                ? !hasStatCost && (illness == null || resourceSpent == 0)
                      ? 'Skill attivata: ${arti[artIndex].nome} / ${skill.nome} → livello ${artLevelRoman(livelloNuovo)}. Art -$activationCost. Nessun consumo di statistiche.'
                      : 'Skill attivata: ${arti[artIndex].nome} / ${skill.nome} → livello ${artLevelRoman(livelloNuovo)}. Art -$activationCost. $paidLabel. Maestria +${masteryPreview?.appliedIncrease ?? 0} (${skill.oculumMinimoPerLivello(livelloNuovo)}/${skill.oculumMassimoPerLivello(livelloNuovo)}).'
                : activating && art.riteKind == 'emblem'
                ? 'Skill attivata · ${art.nome} / ${skill.nome} · ${artLevelRoman(livelloNuovo)} · Solo ricarica.'
                : 'Livello Skill ridotto: ${arti[artIndex].nome} / ${skill.nome} → livello ${artLevelRoman(livelloNuovo)}.',
            activationCost > 0
                ? !hasStatCost && (illness == null || resourceSpent == 0)
                      ? 'Skill activated: ${arti[artIndex].nome} / ${skill.nome} → level ${artLevelRoman(livelloNuovo)}. Art -$activationCost. No stat cost.'
                      : 'Skill activated: ${arti[artIndex].nome} / ${skill.nome} → level ${artLevelRoman(livelloNuovo)}. Art -$activationCost. $paidLabel. Mastery +${masteryPreview?.appliedIncrease ?? 0} (${skill.oculumMinimoPerLivello(livelloNuovo)}/${skill.oculumMassimoPerLivello(livelloNuovo)}).'
                : activating && art.riteKind == 'emblem'
                ? 'Skill activated · ${art.nome} / ${skill.nome} · ${artLevelRoman(livelloNuovo)} · Cooldown only.'
                : 'Skill level reduced: ${arti[artIndex].nome} / ${skill.nome} → level ${artLevelRoman(livelloNuovo)}.',
          )
        : t(
            'Skill disattivata: ${arti[artIndex].nome} / ${skill.nome}.',
            'Skill deactivated: ${arti[artIndex].nome} / ${skill.nome}.',
          );
    if (dtDebuff > 0) {
      risultato += t(
        ' Debuff integritÃ  critica: +$dtDebuff DT.',
        ' Critical integrity debuff: +$dtDebuff DT.',
      );
    }
    if (ultimoDannoNucleoEvitato) {
      risultato += t(
        ' Fortuna: il Nucleo non perde Integrità.',
        ' Luck: the Core loses no Integrity.',
      );
    }
    if (learningTitleCreated) {
      risultato += t(
        '\nTitolo d’Apprendimento creato e modificabile nella sezione Titoli.',
        '\nLearning Title created and editable in the Titles section.',
      );
    }
    if (statiOculumAttivati.isNotEmpty) {
      risultato +=
          '\n${t('Stati attivati dalla Skill', 'States activated by the Skill')}: ${statiOculumAttivati.join(', ')}.';
    }
    if (fatigueMessage != null) {
      risultato += '\n$fatigueMessage';
    }
    if (masteryPreview?.reached == true ||
        (masteryPreview != null &&
            skill.oculumMassimoPerLivello(livelloNuovo) >= masteryLimit)) {
      risultato += t(
        '\nMassimale di Maestria raggiunto.',
        '\nMastery maximum reached.',
      );
    }
    if (activating && livelloNuovo > 0) {
      recordSkillActivationSpent(
        artSkillActivationKey(art, skill),
        <String, num>{
          ...?tearPayment,
          if (tearPayment == null) costResource: resourceSpent,
        },
      );
      final structuredMessages = applyStructuredEffectsOnActivation(
        rockSlimeBlock
            ? oculumRockSlimeEffects(
                'rock_slime_ball',
                livelloNuovo - 1,
                block: true,
              )
            : oculumResolveAbilityEffects(
                skill.effettiPerLivello[livelloNuovo - 1],
                skill.testoEvoluzione(livelloNuovo),
                subtraits: hiddenEyeStats,
                investedOculum: true,
                legacyQuickCommands: true,
              ),
        source: '${art.nome} / ${skill.nome} ${artLevelRoman(livelloNuovo)}',
        sourceCooldown: structuredCooldown,
        level: livelloNuovo,
        spentResources: <String, num>{
          ...?tearPayment,
          if (tearPayment == null) costResource: resourceSpent,
        },
      );
      structuredMessages.addAll(
        applyAutomaticStatTheft(
          skill,
          livelloNuovo,
          resourceUse,
          '${art.nome} / ${skill.nome} ${artLevelRoman(livelloNuovo)}',
        ),
      );
      structuredMessages.addAll(
        await activateSpineHedgehogSkill(
          art,
          skill,
          livelloNuovo,
          spineOculumBefore,
          spent: resourceSpent,
        ),
      );
      if (structuredMessages.isNotEmpty) {
        risultato +=
            '\n${t('Effetti attivati', 'Activated effects')}:\n'
            '${structuredMessages.join('\n')}';
      }
    }

    aggiungiLog(risultato);
    // Ogni cambio di livello modifica i bonus calcolati da Art/Skill. Anche
    if (art.skills.any((s) => s.nome == 'Armatura sottopelle')) {
      sendRealtimeDiceRoll(
        label: risultato,
        roll: 0,
        bonus: 0,
        total: 0,
        forceMasterVisible: true,
      );
    }
    // quando non viene spesa una risorsa (soprattutto nella disattivazione),
    // la Scheda deve ricalcolare subito Danno, Difesa e statistiche: prima
    // rimaneva visualizzato il valore precedente fino al Riposo.
    invalidateDerivedDataCaches(notifyHiddenEyeCards: false);
    scheduleHiddenEyeDerivedCardsRefresh();
    scheduleInputUiRefresh(delay: Duration.zero);
    // Stato, bonus e UI vengono notificati prima della persistenza.
    notifyArtSkillLevelChanged(artIndex, skillIndex);
    if (activationCost > 0) {
      notifyArtIntegrityChanged(artIndex);
    }
    notifyDiceResultChanged();

    scheduleArtSkillLevelSave(artIndex, skillIndex);
    if (activationCost > 0) scheduleArtIntegritySave(<int>[artIndex]);
    if (resourceUse != null &&
        (resourceUse.limitsChanged ||
            (masteryPreview?.appliedIncrease ?? 0) > 0)) {
      recordArtSkillOculumProgress(artIndex, skillIndex);
    }
    if (resourceSpent > 0) {
      invalidateDerivedDataCaches(notifyHiddenEyeCards: false);
      scheduleHiddenEyeDerivedCardsRefresh();
      if (costResource == 'oculum' ||
          (illness != null && tearPayment?.containsKey('oculum') == true)) {
        scheduleRealtimeOculumChanged();
        recordCurrentOculumProgress();
      } else {
        recordExperienceProgress();
      }
      programmaSalvataggio(
        invalidateCaches: false,
        delay: const Duration(milliseconds: 2200),
      );
    }

    final fateStateBefore = titoli
        .where((title) => title.chiaveSistema.startsWith('fate_title_'))
        .map((title) => '${title.chiaveSistema}:${title.buff}')
        .join('|');
    controllaTitoliDelFatoAutomatici(silenzioso: true, salva: false);
    final fateStateAfter = titoli
        .where((title) => title.chiaveSistema.startsWith('fate_title_'))
        .map((title) => '${title.chiaveSistema}:${title.buff}')
        .join('|');
    if (fateStateAfter != fateStateBefore) {
      programmaSalvataggio(
        invalidateCaches: false,
        delay: const Duration(milliseconds: 3200),
      );
    }
  }

  Widget skillLevelSelector({
    required int artIndex,
    required int skillIndex,
    required int livelloAttuale,
  }) {
    final maxLevel = artMaxLevel(arti[artIndex]);
    ensureArtIntegrityValue(artIndex);
    return ValueListenableBuilder<int>(
      valueListenable: artIntegrityListenable(artIndex),
      builder: (context, integrity, child) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (int lvl = 0; lvl <= maxLevel; lvl++)
            ChoiceChip(
              selected: livelloAttuale == lvl,
              label: Text(lvl == 0 ? '0' : artLevelRoman(lvl)),
              selectedColor: tertiaryColor.withValues(alpha: 0.75),
              backgroundColor: Colors.black.withValues(alpha: 0.35),
              labelStyle: TextStyle(
                color: livelloAttuale == lvl ? Colors.black : Colors.white,
                fontWeight: FontWeight.bold,
              ),
              side: BorderSide(
                color: livelloAttuale == lvl
                    ? tertiaryColor
                    : primaryColor.withValues(alpha: 0.45),
              ),
              onSelected:
                  lvl == livelloAttuale ||
                      (!_riteUsesNoIntegrity(arti[artIndex]) &&
                          !oculumArtCanActivate(
                            integrity,
                            cost: artUseCost(
                              oculumArtSkillLevelChangeCost(
                                previousLevel: livelloAttuale,
                                nextLevel: lvl,
                              ),
                            ),
                          ))
                  ? null
                  : (_) {
                      unawaited(
                        impostaLivelloSkillArt(
                          artIndex: artIndex,
                          skillIndex: skillIndex,
                          nuovoLivello: lvl,
                        ),
                      );
                    },
            ),
        ],
      ),
    );
  }

  Widget evolutionFrame({
    required String livello,
    required String value,
    required void Function(String) onChanged,
    required Color colore,
    bool active = false,
    Key? textFieldKey,
    int? oculumMinimum,
    int? oculumMaximum,
    ValueChanged<int>? onOculumMinimumChanged,
    ValueChanged<int>? onOculumMaximumChanged,
    bool oculumCostDisabled = false,
    ValueChanged<bool>? onOculumCostDisabledChanged,
    bool masteryGrowthEnabled = true,
    ValueChanged<bool>? onMasteryGrowthEnabledChanged,
    String costResource = 'oculum',
    ValueChanged<String>? onCostResourceChanged,
    bool automaticCost = false,
    ValueChanged<bool>? onAutomaticCostChanged,
    Widget? structuredEffects,
  }) {
    final cleanedValue = cleanUiText(value);
    final normalizedCostResource = oculumNormalizeArtSkillCostResource(
      costResource,
      legacyOculumDisabled: oculumCostDisabled,
    );
    final costResourceLabel = oculumArtSkillCostResourceLabel(
      normalizedCostResource,
      english: linguaInglese,
    );
    final materialResources = <String>{
      for (final item in inventario)
        if (item.nome.trim().isNotEmpty)
          'material:${oculumNormalizeText(item.nome).replaceAll(' ', '')}',
    }.toList(growable: false)..sort();
    final costResourceOptions = <String>[
      ...oculumArtSkillCostResourceKeys,
      for (final item in inventario)
        'item:${oculumNormalizeText(item.nome).replaceAll(' ', '')}',
      ...materialResources,
      for (final material in materialResources) 'oculum+$material',
      for (var index = 0; index < materialResources.length; index++)
        for (var other = index + 1; other < materialResources.length; other++)
          '${materialResources[index]}+${materialResources[other]}',
    ];
    if (!costResourceOptions.contains(normalizedCostResource)) {
      costResourceOptions.add(normalizedCostResource);
    }
    final quickCommands = parseTitleQuickCommands(cleanedValue).entries.toList()
      ..sort(
        (a, b) => quickCommandSortIndex(
          a.key,
        ).compareTo(quickCommandSortIndex(b.key)),
      );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (onAutomaticCostChanged != null)
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: automaticCost,
            onChanged: onAutomaticCostChanged,
            title: Text(t('Costo dal testo', 'Cost from text')),
            subtitle: Text(
              t(
                'Costo: (1/10) Oculum; massimo crescita: 20. I bonus seguono il costo.',
                'Cost: (1/10) Oculum; massimo crescita: 20. Bonuses follow the cost.',
              ),
            ),
          ),
        if (onCostResourceChanged != null) ...[
          Text(
            normalizedCostResource == 'nessuna'
                ? t('Costo: nessuno', 'Cost: none')
                : '${t('Costo', 'Cost')}: $oculumMinimum/$oculumMaximum $costResourceLabel',
            style: TextStyle(color: colore, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: normalizedCostResource,
            dropdownColor: const Color(0xFF10121A),
            isExpanded: true,
            decoration: fieldDecoration(
              t('Costo — risorsa consumata', 'Cost — consumed resource'),
            ),
            items: [
              for (final resource in costResourceOptions)
                DropdownMenuItem<String>(
                  value: resource,
                  child: Text(
                    oculumArtSkillCostResourceLabel(
                      resource,
                      english: linguaInglese,
                    ),
                  ),
                ),
            ],
            onChanged: (value) {
              if (value != null) onCostResourceChanged(value);
            },
          ),
          const SizedBox(height: 5),
          smallInfoText(
            normalizedCostResource == 'nessuna'
                ? t(
                    'Questa evoluzione non consuma statistiche. Il costo Integrità Art resta invariato.',
                    'This evolution consumes no stats. Its Art Integrity cost is unchanged.',
                  )
                : t(
                    'Min e Max indicano quanta $costResourceLabel può essere consumata durante l’attivazione.',
                    'Min and Max define how much $costResourceLabel can be consumed on activation.',
                  ),
          ),
        ],
        if (onCostResourceChanged == null &&
            onOculumCostDisabledChanged != null) ...[
          const SizedBox(height: 8),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: oculumCostDisabled,
            onChanged: onOculumCostDisabledChanged,
            title: Text(
              t('Disabilita costo Oculum', 'Disable Oculum cost'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              t(
                'Questa evoluzione si attiva senza spendere Oculum. Il costo Integrita Art resta invariato.',
                'This evolution activates without spending Oculum. Its Art Integrity cost is unchanged.',
              ),
            ),
          ),
        ],
        if (onMasteryGrowthEnabledChanged != null) ...[
          const SizedBox(height: 4),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: masteryGrowthEnabled,
            onChanged: onMasteryGrowthEnabledChanged,
            title: Text(
              t('Aumento massimo Oculum', 'Oculum maximum growth'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              masteryGrowthEnabled
                  ? t(
                      'Attivo: il massimo può crescere fino alla forma successiva.',
                      'Enabled: the maximum can grow up to the next form.',
                    )
                  : t(
                      'Bloccato: il costo funziona, ma il massimo non aumenta.',
                      'Locked: the cost still works, but the maximum does not grow.',
                    ),
            ),
            secondary: Icon(
              masteryGrowthEnabled ? Icons.trending_up : Icons.lock_outline,
              color: masteryGrowthEnabled ? tertiaryColor : Colors.orangeAccent,
            ),
          ),
        ],
        Row(
          children: [
            Expanded(
              child: Text(
                '$livello / $cleanedValue',
                style: TextStyle(
                  color: active ? tertiaryColor : colore,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
            ),
            if (active)
              Tooltip(
                message: t(
                  'Forma attiva: i tag rapidi qui scritti sono nei calcoli.',
                  'Active form: quick tags written here are counted.',
                ),
                child: Icon(Icons.bolt, color: tertiaryColor, size: 18),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: campoModello(
                fieldKey: textFieldKey,
                label: '$livello / ???',
                initialValue: cleanedValue,
                onChanged: onChanged,
                maxLines: 3,
                helper: t(
                  'Costo: (1/10) Oculum; massimo crescita: 20. Poi descrivi i bonus: @VC+10 @Difesa+15',
                  'Describe the evolution and use real commands. Example: @VC+10 @Difesa+15',
                ),
                showCommandHelp: true,
              ),
            ),
            if (oculumMinimum != null &&
                oculumMaximum != null &&
                onOculumMinimumChanged != null &&
                onOculumMaximumChanged != null) ...[
              const SizedBox(width: 8),
              SizedBox(
                width: 68,
                child: campoModello(
                  fieldKey: ValueKey('${textFieldKey}_oculum_min'),
                  label: 'Min',
                  initialValue: '$oculumMinimum',
                  onChanged: (value) =>
                      onOculumMinimumChanged(readIntValue(value)),
                  enableCommandAutocomplete: false,
                  keyboardType: TextInputType.number,
                  inputFormatters: oculumNonNegativeIntegerFormatters,
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 68,
                child: campoModello(
                  fieldKey: ValueKey('${textFieldKey}_oculum_max'),
                  label: 'Max',
                  initialValue: '$oculumMaximum',
                  onChanged: (value) =>
                      onOculumMaximumChanged(readIntValue(value)),
                  enableCommandAutocomplete: false,
                  keyboardType: TextInputType.number,
                  inputFormatters: oculumNonNegativeIntegerFormatters,
                ),
              ),
            ],
          ],
        ),
        if (quickCommands.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final entry in quickCommands)
                Chip(
                  label: Text(
                    '@${entry.key} ${entry.value >= 0 ? '+' : ''}${entry.value}',
                  ),
                  avatar: Icon(
                    active ? Icons.check_circle : Icons.radio_button_unchecked,
                    size: 16,
                  ),
                  backgroundColor: active
                      ? tertiaryColor.withValues(alpha: 0.18)
                      : Colors.black26,
                  side: BorderSide(
                    color: active ? tertiaryColor : Colors.grey.shade700,
                  ),
                  labelStyle: TextStyle(
                    color: active ? tertiaryColor : Colors.grey.shade300,
                    fontWeight: FontWeight.w800,
                  ),
                ),
            ],
          ),
        ],
        ?structuredEffects,
      ],
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: active
            ? colore.withValues(alpha: 0.10)
            : Colors.black.withValues(alpha: 0.30),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active ? tertiaryColor : colore.withValues(alpha: 0.70),
          width: active ? 1.6 : 1.1,
        ),
      ),
      child: Material(type: MaterialType.transparency, child: content),
    );
  }

  Widget fateTitlesExplanationPanel() {
    return gothicPanel(
      borderColor: secondaryColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t(
              'Titoli del Fato — Regola corretta',
              'Fate Titles — Correct Rule',
            ),
            style: TextStyle(
              color: tertiaryColor,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          smallInfoText(
            t(
              'I Titoli del Fato non si ottengono perché il personaggio sale di livello. Si ottengono quando le Skill della prima Art raggiungono determinate soglie. Questo rende il Titolo una conseguenza della crescita dell’Art, non della semplice esperienza numerica.',
              'Fate Titles are not gained because the character levels up. They are gained when the Skills of the first Art reach specific thresholds. This makes the Title a consequence of Art growth, not simple numerical experience.',
            ),
          ),
          const SizedBox(height: 12),
          Text(
            t('Soglie:', 'Thresholds:'),
            style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          smallInfoText(
            t(
              '• Primo Titolo del Fato: prima Skill della prima Art al livello 1.\n'
                  '• Secondo Titolo del Fato: seconda Skill della prima Art al livello 2.\n'
                  '• Terzo Titolo del Fato: terza Skill della prima Art al livello 3.',
              '• First Fate Title: first Skill of the first Art at level 1.\n'
                  '• Second Fate Title: second Skill of the first Art at level 2.\n'
                  '• Third Fate Title: third Skill of the first Art at level 3.',
            ),
          ),
          const SizedBox(height: 12),
          Text(
            t('Mastery Skill:', 'Skill Mastery:'),
            style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          smallInfoText(
            t(
              'Usando certe Skill aumenti di 1 l\'Oculum spendibile su quella Skill; se la usi al massimo della potenza aumenta di 2. Quando la masteri ottieni un Titolo d\'Apprendimento e puoi usare la forma successiva con il suo massimale di Oculum.',
              'By using certain Skills, the spendable Oculum for that Skill increases by 1; if used at maximum power, it increases by 2. When mastered, it grants a Learning Title and lets you use the next form with its Oculum cap.',
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: controllaTitoliDelFatoAutomatici,
            icon: const Icon(Icons.auto_awesome),
            style: ElevatedButton.styleFrom(
              backgroundColor: tertiaryColor,
              foregroundColor: tertiaryColor.computeLuminance() > 0.45
                  ? Colors.black
                  : Colors.white,
              minimumSize: const Size.fromHeight(46),
            ),
            label: Text(
              t(
                'Controlla e crea Titoli del Fato',
                'Check and create Fate Titles',
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool artSkillBonusAttivo(ArtSkill target) {
    for (final art in arti) {
      if (!art.sbloccata) continue;
      for (final skill in art.skills) {
        if (identical(skill, target) && skill.livello > 0) {
          return true;
        }
      }
    }
    return false;
  }

  int artSkillLivelloAttivo(ArtSkill target) {
    for (final art in arti) {
      if (!art.sbloccata || !art.inUso) continue;
      for (final skill in art.skills) {
        if (identical(skill, target)) return artSkillBonusLevel(skill);
      }
    }
    return 0;
  }

  Widget artSkillBonusFields(ArtSkill skill) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t('Bonus forma / skill', 'Form / skill bonuses'),
          style: TextStyle(
            color: tertiaryColor,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 6),
        smallInfoText(
          t(
            'I bonus valgono quando questa Skill/Forma ha almeno livello 1.',
            'Bonuses count when this Skill/Form has at least level 1.',
          ),
          color: tertiaryColor,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: campoModello(
                label: t('Resilienza +', 'Resilience +'),
                initialValue: '${skill.resilienza}',
                onChanged: (value) {
                  final nuovo = readIntValue(value);
                  final livello = artSkillLivelloAttivo(skill);
                  if (livello > 0) {
                    applicaBonusAttuali(
                      resilienza: (nuovo - skill.resilienza) * livello,
                    );
                  }
                  skill.resilienza = nuovo;
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: campoModello(
                label: t('Volontà +', 'Will +'),
                initialValue: '${skill.volonta}',
                onChanged: (value) {
                  final nuovo = readIntValue(value);
                  final livello = artSkillLivelloAttivo(skill);
                  if (livello > 0) {
                    applicaBonusAttuali(
                      volonta: (nuovo - skill.volonta) * livello,
                    );
                  }
                  skill.volonta = nuovo;
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: campoModello(
                label: 'Materia +',
                initialValue: '${skill.materia}',
                onChanged: (value) {
                  final nuovo = readIntValue(value);
                  final livello = artSkillLivelloAttivo(skill);
                  if (livello > 0) {
                    applicaBonusAttuali(
                      materia: (nuovo - skill.materia) * livello,
                    );
                  }
                  skill.materia = nuovo;
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: campoModello(
                label: 'Oculum +',
                initialValue: '${skill.oculum}',
                onChanged: (value) {
                  final nuovo = readIntValue(value);
                  final livello = artSkillLivelloAttivo(skill);
                  if (livello > 0) {
                    applicaBonusAttuali(
                      oculum: (nuovo - skill.oculum) * livello,
                    );
                  }
                  skill.oculum = nuovo;
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: campoModello(
                label: t('Danni +', 'Damage +'),
                initialValue: '${skill.danni}',
                onChanged: (value) => skill.danni = readIntValue(value),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: campoModello(
                label: t('Difesa +', 'Defense +'),
                initialValue: '${skill.difesa}',
                onChanged: (value) => skill.difesa = readIntValue(value),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Color artAccentColor(int artIndex) {
    if (artIndex == 0) return primaryColor;
    if (artIndex == 1) return tertiaryColor;
    return secondaryColor;
  }

  String artOpenDefaultName(int artIndex) {
    return '${t('Open Art', 'Art Open')} ${artIndex + 1}';
  }

  String artOpenDisplayName(CharacterArt art, int artIndex) {
    final clean = art.openName.trim();
    return clean.isEmpty ? artOpenDefaultName(artIndex) : clean;
  }

  Future<void> usaOpenArt(int artIndex) async {
    if (parasiteInfested && !parasiteOwnerLocked) {
      aggiungiLog('[PARASSITA] Il controllore non può usare Open.');
      return;
    }
    if (artIndex < 0 || artIndex >= arti.length) return;
    final targetArt = arti[artIndex];
    if (oculumBottledCloudArt(targetArt)) {
      await useBottledCloudOpen(targetArt, artIndex);
      return;
    }
    if (oculumGuardianGoldArt(targetArt)) {
      await useGuardianGoldOpen(targetArt, artIndex);
      return;
    }
    if (oculumLunarGuardianArt(targetArt)) {
      await useLunarGuardianOpen(targetArt, artIndex);
      return;
    }
    if (!targetArt.openAttiva && !canStartArtOpenCycle(targetArt)) {
      aggiungiLog('Open non ancora recuperata con i riposi.');
      return;
    }
    if (!targetArt.openAttiva &&
        (!targetArt.inUso || targetArt.switchPhase.isNotEmpty)) {
      risultato =
          'Open non disponibile: seleziona l’Art e completa il turno senza essere colpito.';
      aggiungiLog(risultato);
      notifyDiceResultChanged();
      return;
    }
    if (!targetArt.openAttiva) {
      final required = int.tryParse(
        RegExp(
              r'Richiede livello\s+(\d+)',
              caseSensitive: false,
            ).firstMatch(targetArt.openDescription)?.group(1) ??
            '',
      );
      if (required != null && leggiNumero(livelloController) < required) {
        risultato = 'Open bloccata: richiede livello $required.';
        aggiungiLog(risultato);
        notifyDiceResultChanged();
        return;
      }
      final blockedCooldowns = <OculumAbilityCooldown>[
        ?targetArt.openDescriptionCooldown,
        ?targetArt.openBuffCooldown,
      ].where((cooldown) => !cooldown.ready).toList();
      if (blockedCooldowns.isNotEmpty) {
        final cooldown = blockedCooldowns.first;
        risultato =
            '${t('Open in cooldown', 'Open on cooldown')}: '
            '${cooldown.remaining} ${cooldown.unit}.';
        aggiungiLog(risultato);
        notifyDiceResultChanged();
        return;
      }
    }
    final weakOpen = oculumIsMonsterWeakOpen(targetArt);
    final activationCost =
        !targetArt.hasIntegrity ||
            weakOpen ||
            oculumRecognizedArtKind(targetArt) == 'emblem'
        ? 0
        : artUseCost(oculumArtActivationCost);
    if (artOpenSbloccata(targetArt) && !targetArt.openAttiva) {
      ensureArtIntegrityValue(artIndex);
      if (!oculumArtCanActivate(
        targetArt.integritaCorrente,
        cost: activationCost,
      )) {
        risultato = t(
          'Art bloccata: servono $activationCost punti integrità per attivare ${artOpenDisplayName(targetArt, artIndex)}; ne restano ${targetArt.integritaCorrente}.',
          'Art locked: $activationCost integrity points are required to activate ${artOpenDisplayName(targetArt, artIndex)}; ${targetArt.integritaCorrente} remain.',
        );
        aggiungiLog(risultato);
        notifyDiceResultChanged();
        return;
      }
    }
    if (!targetArt.openAttiva &&
        artOpenSbloccata(targetArt) &&
        targetArt.descrizione.startsWith('Art del ')) {
      if (!await resolveBalancedOpen(targetArt, activation: true)) return;
      if (!mounted ||
          artIndex >= arti.length ||
          !identical(arti[artIndex], targetArt)) {
        return;
      }
    }
    var activated = false;
    var dtDebuff = 0;

    setState(() {
      final art = arti[artIndex];
      final requiredLevel = artMaxLevel(art);
      final requiredRoman = artLevelRoman(requiredLevel);
      if (!artOpenSbloccata(art)) {
        art.openAttiva = false;
        removeActiveStructuredEffectsForSourcePrefix(
          artOpenDisplayName(art, artIndex),
        );
        risultato = t(
          'Open Art bloccata: completa tutte le Skill di ${art.nome} al livello $requiredRoman.',
          'Art Open locked: complete every Skill of ${art.nome} to level $requiredRoman.',
        );
        aggiungiLog(risultato);
        return;
      }

      if (art.openAttiva) {
        deactivateArtOpenBuffCycle(art);
        rimarginaHpDaAumentoResilienza(-artOpenQuickResilienzaBonus(art));
        art.openAttiva = false;
        removeActiveStructuredEffectsForSourcePrefix(
          artOpenDisplayName(art, artIndex),
        );
        art.openBuffCooldown?.remaining = 0;
      } else {
        recordArtOpenCycleActivation(art);
        if (!isDefiledArt(art)) {
          disattivaTutteLeOpen(exceptArt: art);
        }
        art.openAttiva = true;
        clearParasite(killed: true);
        art.openUsedSinceLongRest = true;
        art.openDescriptionCooldown?.activate();
        art.openBuffCooldown?.activate();
        dtDebuff = consumeArtIntegrityAndResolveDebuff(
          artIndex,
          activationCost,
          skillLevel: 3,
        );
        activated = true;
        rimarginaHpDaAumentoResilienza(artOpenQuickResilienzaBonus(art));
      }
      risultato = art.openAttiva
          ? '${t('Open Art attivata', 'Art Open activated')}: ${artOpenDisplayName(art, artIndex)}'
          : '${t('Open Art disattivata', 'Art Open deactivated')}: ${artOpenDisplayName(art, artIndex)}';
      if (dtDebuff > 0) {
        risultato += t(
          ' Debuff integrità critica: +$dtDebuff DT.',
          ' Critical integrity debuff: +$dtDebuff DT.',
        );
      }
      if (ultimoDannoNucleoEvitato) {
        risultato += t(
          ' Fortuna: il Nucleo non perde Integrità.',
          ' Luck: the Core loses no Integrity.',
        );
      }
      aggiungiLog(risultato);
    });

    if (activated) {
      final art = arti[artIndex];
      final structuredMessages =
          applyStructuredEffectsOnActivation(<OculumStructuredEffect>[
            ...oculumResolveAbilityEffects(
              art.openDescriptionEffects,
              art.openDescription,
              subtraits: hiddenEyeStats,
              legacyQuickCommands: true,
            ),
            ...oculumResolveAbilityEffects(
              art.openBuffEffects,
              art.openBuff,
              subtraits: hiddenEyeStats,
              legacyQuickCommands: true,
            ),
          ], source: artOpenDisplayName(art, artIndex));
      tagOpenLifecycleBuffEffects(
        artOpenLifecycle(art).id,
        artOpenDisplayName(art, artIndex),
      );
      if (structuredMessages.isNotEmpty) {
        setState(() {
          risultato +=
              '\n${t('Effetti Open attivati', 'Activated Open effects')}:\n'
              '${structuredMessages.join('\n')}';
          aggiungiLog(risultato);
        });
      }
      if (!weakOpen) {
        notifyArtIntegrityChanged(artIndex);
        scheduleArtIntegritySave(<int>[artIndex], immediate: true);
      }
    }

    scheduleRealtimeOculumChanged();
    if (!activated || weakOpen) programmaSalvataggio();
    if (activated && mounted) {
      await finishParsedAbilityTargets(targetArt.openDescription);
    }
  }

  Future<void> usaSkillOpenMostro(int artIndex) async {
    if (artIndex < 0 || artIndex >= arti.length) return;
    final art = arti[artIndex];
    if (!art.sbloccata ||
        !art.inUso ||
        !artOpenSbloccata(art) ||
        !combatTextRequirementsMet(art.openSkill)) {
      return;
    }
    final cooldown = art.openSkillCooldown;
    if (cooldown != null && !cooldown.ready) return;
    if (art.openName == 'Masso Slime' &&
        art.openSkillEffects.isEmpty &&
        art.skills.any((skill) => skill.nome == 'Palla di Roccia Slime')) {
      await useRockSlimeOpen(art);
      return;
    }
    if (art.openName == 'Pioggia di aculei') {
      await useSpineHedgehogOpen(art);
      return;
    }
    final runicOpen = art.openName == 'Portali del nucleo';
    final runicFight = onlineCombatEncounterId;
    final runicOwner = schedePersonaggio[schedaCorrente];
    if (runicOpen &&
        runicFight.isNotEmpty &&
        runicOwner['runicOpenUsedEncounter'] == runicFight) {
      aggiungiLog('Portali del nucleo: già usato in questo fight.');
      return;
    }
    if (art.descrizione.startsWith('Art del ')) {
      await resolveBalancedOpen(art, activation: false);
      return;
    }
    {
      final effects = bindArtOpenSkillEffects(
        art,
        oculumResolveAbilityEffects(
          art.openSkillEffects,
          art.openSkill,
          subtraits: hiddenEyeStats,
          legacyQuickCommands: true,
        ),
      );
      if (effects.isNotEmpty) {
        final skillOrigin = currentSheetScrollId();
        final skillEncounter = onlineCombatEncounterId;
        final parsedCost = oculumParseAbilityCost(art.openSkill);
        final used = await useConfiguredAbility(
          source: '${artOpenDisplayName(art, artIndex)} · Skill Open',
          effects: effects,
          illness: _illnessChoice(art),
          cost: parsedCost == null
              ? null
              : OculumSkillCost(
                  resource: parsedCost.resource,
                  amountExpression: '${parsedCost.minimum}',
                  variable: parsedCost.maximum != parsedCost.minimum,
                  minimum: parsedCost.minimum,
                  maximum: parsedCost.maximum,
                ),
          cooldown: cooldown,
          valid: () =>
              currentSheetScrollId() == skillOrigin &&
              onlineCombatEncounterId == skillEncounter &&
              arti.contains(art) &&
              art.sbloccata &&
              art.inUso &&
              combatTextRequirementsMet(art.openSkill) &&
              artOpenSbloccata(art),
        );
        if (used && mounted) {
          if (runicOpen && runicFight.isNotEmpty) {
            runicOwner['runicOpenUsedEncounter'] = runicFight;
          }
          await finishParsedAbilityTargets(art.openSkill);
        }
        return;
      }
    }
    final sourceTag = sheetTagAt(schedaCorrente);
    final candidates = masterPartyIndexes()
        .where((index) => index != schedaCorrente)
        .toList();
    int? target;
    if ((modalitaMaster || isMasterHost || realtimeIsMasterRole) &&
        candidates.isNotEmpty) {
      target = await showDialog<int>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('Bersaglio della Skill Open'),
          children: [
            for (final index in candidates)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, index),
                child: Text(nomeSchedaPersonaggio(index)),
              ),
          ],
        ),
      );
      if (target == null) return;
    }
    if (!mounted ||
        sheetTagAt(schedaCorrente) != sourceTag ||
        artIndex >= arti.length ||
        !identical(arti[artIndex], art) ||
        !artOpenSbloccata(art) ||
        !combatTextRequirementsMet(art.openSkill) ||
        !art.inUso ||
        (cooldown != null && !cooldown.ready)) {
      return;
    }
    final type = tipoSchedaController.text.toLowerCase();
    final authoredFaces = art.descrizione.startsWith('Art del ')
        ? int.tryParse(
            RegExp(
                  r'1d(\d+)',
                  caseSensitive: false,
                ).firstMatch(art.openSkill)?.group(1) ??
                '',
          )
        : null;
    final faces =
        authoredFaces ??
        (60 +
                max(0, leggiNumero(livelloController)) ~/ 2 +
                max(0, leggiNumero(gradoController)) * 3 +
                (type.contains('mini')
                    ? 15
                    : type.contains('boss')
                    ? 30
                    : 0))
            .clamp(60, 120);
    final roll = Random.secure().nextInt(faces) + 1;
    final attack = authoredFaces != null ? 0 : dannoTotale();
    final damage = roll + attack;
    if (target != null) {
      applyMasterEnemyQuickHpAction(target, damage: damage);
      final typedOpenDamage = art.openSkillEffects
          .where(
            (effect) =>
                effect.type.trim().toLowerCase() == 'danno' ||
                effect.target.trim().toLowerCase() == 'danni',
          )
          .map((effect) => oculumCombatElementId(effect.elementType))
          .where((element) => element.isNotEmpty)
          .firstOrNull;
      final resolvedElement = typedOpenDamage == null || typedOpenDamage.isEmpty
          ? elementoDannoDominante()
          : typedOpenDamage;
      oculumCombatTheme.resolveOutgoingAction(
        actionId:
            'open-$schedaCorrente-${art.nome}-${DateTime.now().microsecondsSinceEpoch}',
        hitDamageByElement: [
          <String, int>{resolvedElement: damage},
        ],
      );
      oculumCombatTheme.react('outgoing', elementId: resolvedElement);
    }
    setState(() {
      cooldown?.activate();
      final messages = applyStructuredEffectsOnActivation(
        art.openSkillEffects,
        source: '${artOpenDisplayName(art, artIndex)} · Skill Open',
        sourceCooldown: cooldown,
      );
      risultato =
          '${art.openSkill}\nSkill Open: 1d$faces = $roll + Attacco $attack = $damage danni.\n${messages.join('\n')}';
      aggiungiLog(risultato);
      invalidateDerivedDataCaches();
    });
    programmaSalvataggio();
    scheduleRealtimeOculumChanged();
  }

  Future<void> useRockSlimeOpen(CharacterArt art) async {
    if (skillOculumUseDialogOpen) return;
    final sourceTag = sheetTagAt(schedaCorrente);
    final controller = TextEditingController(text: '1');
    int? target;
    final candidates =
        onlineMasterApprovalRequired &&
            (modalitaMaster || isMasterHost || realtimeIsMasterRole)
        ? masterPartyIndexes()
              .where((index) => index != schedaCorrente)
              .toList()
        : <int>[];
    skillOculumUseDialogOpen = true;
    int? selected;
    try {
      selected = await oculumShowDialogUntilClosed<int>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, refresh) => AlertDialog(
            title: const Text('Masso Slime — Schiaccio'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Danni = Oculum immesso ×5 ×2. Disponibile: ${oculumTotale()}. Difesa e Scudi si applicano normalmente.',
                  ),
                  TextField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Oculum da immettere',
                    ),
                    onChanged: (_) => refresh(() {}),
                  ),
                  if (candidates.isNotEmpty)
                    DropdownButtonFormField<int>(
                      initialValue: target,
                      decoration: const InputDecoration(
                        labelText: 'Un bersaglio',
                      ),
                      items: [
                        for (final index in candidates)
                          DropdownMenuItem(
                            value: index,
                            child: Text(nomeSchedaPersonaggio(index)),
                          ),
                      ],
                      onChanged: (value) => refresh(() => target = value),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Annulla'),
              ),
              FilledButton(
                onPressed:
                    (int.tryParse(controller.text) ?? 0) < 1 ||
                        (int.tryParse(controller.text) ?? 0) > oculumTotale() ||
                        (candidates.isNotEmpty && target == null)
                    ? null
                    : () => Navigator.pop(
                        dialogContext,
                        int.parse(controller.text),
                      ),
                child: const Text('Attiva e spendi'),
              ),
            ],
          ),
        ),
      );
    } finally {
      skillOculumUseDialogOpen = false;
      controller.dispose();
    }
    if (!mounted ||
        selected == null ||
        selected < 1 ||
        selected > oculumTotale() ||
        sheetTagAt(schedaCorrente) != sourceTag ||
        !art.inUso ||
        !artOpenSbloccata(art) ||
        (art.openSkillCooldown != null && !art.openSkillCooldown!.ready)) {
      return;
    }
    final spent = spendOculum(selected, scheduleSave: false);
    adjustRecordedStatSpentFromDelta('oculum', -spent);
    recordCurrentOculumProgress();
    final damage = spent * 10;
    if (target != null) {
      applyMasterEnemyQuickHpAction(target!, damage: damage);
      oculumCombatTheme.resolveOutgoingAction(
        actionId:
            'rock-slime-open-$schedaCorrente-${DateTime.now().microsecondsSinceEpoch}',
        hitDamageByElement: [
          <String, int>{'slime': damage},
        ],
      );
      oculumCombatTheme.react('outgoing', elementId: 'slime');
    }
    setState(() {
      art.openSkillCooldown?.activate();
      risultato =
          'Masso Slime — Schiaccio: $spent Oculum ×5 ×2 = $damage danni.${target == null ? ' Da risolvere contro Difesa e Scudi del bersaglio.' : ' Bersaglio: ${nomeSchedaPersonaggio(target!)}.'}';
      aggiungiLog(risultato);
      invalidateDerivedDataCaches();
    });
    sendRealtimeDiceRoll(
      label: risultato,
      roll: 0,
      bonus: damage,
      total: damage,
      forceMasterVisible: true,
    );
    programmaSalvataggio();
    scheduleRealtimeOculumChanged();
  }

  Widget artQuickCommandChips(CharacterArt art) {
    final detected = artQuickBonuses(art);
    if (detected.isEmpty) return const SizedBox.shrink();

    final active = art.sbloccata;
    final entries = detected.entries.toList()
      ..sort(
        (a, b) => quickCommandSortIndex(
          a.key,
        ).compareTo(quickCommandSortIndex(b.key)),
      );

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entry in entries)
          Chip(
            label: Text(
              '@${entry.key} ${entry.value >= 0 ? '+' : ''}${entry.value}',
            ),
            avatar: Icon(
              active ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 17,
            ),
            backgroundColor: active
                ? tertiaryColor.withValues(alpha: 0.18)
                : Colors.black26,
            side: BorderSide(color: active ? tertiaryColor : Colors.grey),
            labelStyle: TextStyle(
              color: active ? tertiaryColor : Colors.grey.shade300,
              fontWeight: FontWeight.w800,
            ),
          ),
      ],
    );
  }

  Widget artStatusPill({
    required String label,
    required Color color,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            cleanUiText(label),
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget artSummaryCard(int artIndex) {
    return AnimatedBuilder(
      animation: artSkillLevelsListenable(artIndex),
      builder: (context, child) => ValueListenableBuilder<bool>(
        valueListenable: artUnlockedListenable(artIndex),
        builder: (context, unlocked, child) => ValueListenableBuilder<bool>(
          valueListenable: artActivationAvailableListenable(artIndex),
          builder: (context, activationAvailable, child) =>
              _artSummaryCardContent(
                artIndex,
                activationAvailable: activationAvailable,
              ),
        ),
      ),
    );
  }

  Widget _artSummaryCardContent(
    int artIndex, {
    required bool activationAvailable,
  }) {
    final art = arti[artIndex];
    final color = artAccentColor(artIndex);
    final maxLevel = artMaxLevel(art);
    final commonLevel = artLivelloComune(art);
    final openUnlocked = artOpenSbloccata(art);
    final openLabel = !openUnlocked
        ? t('Open bloccata', 'Open locked')
        : art.openAttiva
        ? t('Open attiva', 'Open active')
        : activationAvailable
        ? t('Open pronta', 'Open ready')
        : t('Open bloccata', 'Open locked');
    final cleanName = art.nome.trim().isEmpty
        ? '${t('Art', 'Art')} ${artIndex + 1}'
        : art.nome.trim();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => vaiAllaFunzione(
          page: 3,
          anchorId: 'art_$artIndex',
          logTitle: cleanName,
        ),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF090A12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: art.sbloccata
                  ? color.withValues(alpha: 0.70)
                  : Colors.grey.shade700,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    art.sbloccata ? Icons.auto_awesome : Icons.lock_outline,
                    color: art.sbloccata ? color : Colors.grey,
                    size: 18,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      cleanUiText('${t('Art', 'Art')} ${artIndex + 1}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: art.sbloccata ? color : Colors.grey.shade400,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Text(
                    '${artLevelRoman(commonLevel)}/${artLevelRoman(maxLevel)}',
                    style: TextStyle(
                      color: art.sbloccata ? tertiaryColor : Colors.grey,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                cleanUiText(cleanName),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  height: 1.12,
                ),
              ),
              if (art.sbloccata) ...[
                const SizedBox(height: 7),
                artIntegrityAggiustaNucleoControl(artIndex),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  artStatusPill(
                    label: art.sbloccata
                        ? activationAvailable
                              ? t('Sbloccata', 'Unlocked')
                              : t('Bloccata: integrità', 'Locked: integrity')
                        : t('Bloccata', 'Locked'),
                    color: art.sbloccata && activationAvailable
                        ? color
                        : Colors.grey,
                    icon: art.sbloccata && activationAvailable
                        ? Icons.lock_open
                        : Icons.lock_outline,
                  ),
                  artStatusPill(
                    label: openLabel,
                    color: openUnlocked
                        ? (art.openAttiva ? tertiaryColor : color)
                        : Colors.grey,
                    icon: openUnlocked
                        ? (art.openAttiva ? Icons.flash_on : Icons.auto_awesome)
                        : Icons.lock_outline,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget artSummaryStrip() {
    if (arti.isEmpty) return const SizedBox.shrink();

    return gothicPanel(
      borderColor: primaryColor.withValues(alpha: 0.65),
      padding: const EdgeInsets.all(10),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 980
              ? min(3, arti.length)
              : constraints.maxWidth >= 620
              ? min(2, arti.length)
              : 1;
          const gap = 8.0;
          final itemWidth =
              (constraints.maxWidth - gap * (columns - 1)) / columns;

          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (int i = 0; i < arti.length; i++)
                SizedBox(width: itemWidth, child: artSummaryCard(i)),
            ],
          );
        },
      ),
    );
  }

  Widget artOpenPanel(int artIndex) {
    return AnimatedBuilder(
      animation: artSkillLevelsListenable(artIndex),
      builder: (context, child) => _artOpenPanelContent(artIndex),
    );
  }

  Widget _artOpenPanelContent(int artIndex) {
    final art = arti[artIndex];
    final color = artAccentColor(artIndex);
    final unlocked = artOpenSbloccata(art);
    final level = artLivelloComune(art);
    final requiredLevel = artMaxLevel(art);
    final requiredRoman = artLevelRoman(requiredLevel);
    final activeBonuses = artQuickBonuses(art);
    final weakOpen = oculumIsMonsterWeakOpen(art);
    final activationCost = weakOpen ? 0 : artUseCost(oculumArtActivationCost);

    return functionAnchor(
      'art_${artIndex}_open',
      gothicPanel(
        borderColor: unlocked
            ? (art.openAttiva ? tertiaryColor : color)
            : Colors.grey.shade700,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  unlocked
                      ? (art.openAttiva ? Icons.lock_open : Icons.auto_awesome)
                      : Icons.lock_outline,
                  color: unlocked ? tertiaryColor : Colors.grey,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    artOpenDisplayName(art, artIndex),
                    style: TextStyle(
                      color: unlocked ? tertiaryColor : Colors.grey.shade300,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<bool>(
              valueListenable: artActivationAvailableListenable(artIndex),
              builder: (context, activationAvailable, child) => smallInfoText(
                unlocked && !art.openAttiva && !activationAvailable
                    ? t(
                        'Art bloccata: servono $activationCost punti integrità; ne restano ${art.integritaCorrente}.',
                        'Art locked: $activationCost integrity points are required; ${art.integritaCorrente} remain.',
                      )
                    : unlocked
                    ? t(
                        'Open sbloccata: puoi attivarla. I tag rapidi scritti nella Open valgono finche resta attiva.',
                        'Open unlocked: you can activate it. Quick tags written in the Open count while it stays active.',
                      )
                    : art.riteKind == 'defiled'
                    ? t(
                        'Sblocca la forma V di ogni Skill per accedere all’Open. Puoi poi scegliere qualsiasi forma.',
                        'Unlock form V of every Skill to access this Open. You can then select any form.',
                      )
                    : weakOpen
                    ? t('Richiede livello 3.', 'Requires level 3.')
                    : t(
                        'Open bloccata: porta tutte le Skill di questa Art al livello $requiredRoman. Livello comune attuale: ${artLevelRoman(level)}/$requiredRoman.',
                        'Open locked: bring every Skill in this Art to level $requiredRoman. Current shared level: ${artLevelRoman(level)}/$requiredRoman.',
                      ),
                color: unlocked && (art.openAttiva || activationAvailable)
                    ? tertiaryColor
                    : Colors.grey.shade400,
              ),
            ),
            const SizedBox(height: 12),
            smallInfoText(
              t(
                'Open: effetto che si manifesta quando le condizioni sono soddisfatte. Open Buff è il bonus passivo o temporaneo mentre l’Open è attivo; Open Skill è la nuova capacità resa disponibile.',
                'Open: an effect that manifests when its conditions are met. Open Buff is the passive or temporary bonus while the Open is active; Open Skill is the new ability it unlocks.',
              ),
              color: Colors.grey.shade300,
            ),
            const SizedBox(height: 8),
            campoModello(
              fieldKey: ValueKey('art_${artIndex}_open_name'),
              label: t('Nome Open Art', 'Art Open Name'),
              initialValue: art.openName,
              onChanged: (value) => art.openName = value,
            ),
            const SizedBox(height: 8),
            campoModello(
              fieldKey: ValueKey('art_${artIndex}_open_description'),
              label: t('Descrizione Open Art', 'Art Open Description'),
              initialValue: art.openDescription,
              onChanged: (value) => art.openDescription = value,
              maxLines: 2,
              helper: t(
                'Spiega quando e come si manifesta l’Open.',
                'Explain when and how the Open manifests.',
              ),
              showCommandHelp: true,
            ),
            const SizedBox(height: 8),
            campoModello(
              fieldKey: ValueKey('art_${artIndex}_open_buff'),
              label: t('Open Buff @ Art', 'Art Open @ Buff'),
              initialValue: art.openBuff,
              onChanged: (value) => art.openBuff = value,
              maxLines: 2,
              helper: '@VC+10 @Difesa+15 @Danni+Vol/2 Fuoco @ScudoOculum+5',
              showCommandHelp: true,
            ),
            const SizedBox(height: 8),
            campoModello(
              fieldKey: ValueKey('art_${artIndex}_open_skill'),
              label: t('Open Skill', 'Open Skill'),
              initialValue: art.openSkill,
              onChanged: (value) => art.openSkill = value,
              maxLines: 2,
              helper: t(
                'Nuova capacità resa disponibile dall’Open. Esempio: @Danni+3',
                'New ability made available by the Open. Example: @Danni+3',
              ),
              showCommandHelp: true,
            ),
            const SizedBox(height: 8),
            Text(
              t('Comandi guidati Open', 'Guided Open commands'),
              style: TextStyle(
                color: tertiaryColor,
                fontWeight: FontWeight.bold,
              ),
            ),
            campoModello(
              fieldKey: ValueKey('art_${artIndex}_open_description_type'),
              label: t('Tipo Open Description', 'Open Description type'),
              initialValue: art.openDescriptionType,
              helper: t(
                'Esempio: Ghiaccio, Fuoco, Fisico',
                'Example: Ice, Fire, Physical',
              ),
              onChanged: (value) => art.openDescriptionType = value,
            ),
            structuredCooldownEditor(
              cooldown: art.openDescriptionCooldown,
              storageId: 'art_${artIndex}_open_description',
              onChanged: (value) {
                setState(() => art.openDescriptionCooldown = value);
              },
            ),
            structuredEffectsEditor(
              effects: art.openDescriptionEffects,
              freeText: art.openDescription,
              storageId: 'art_${artIndex}_open_description',
              onChanged: invalidateDerivedDataCaches,
            ),
            combatPlacementTypeEditor(
              fieldKey: ValueKey('art_${artIndex}_open_skill_type'),
              label: t('Tipo Open Skill', 'Open Skill type'),
              initialValue: art.openSkillType,
              onChanged: (value) => art.openSkillType = value,
            ),
            if (art.openSkill.trim().isNotEmpty ||
                art.openSkillEffects.isNotEmpty) ...[
              FilledButton.icon(
                onPressed:
                    art.sbloccata &&
                        art.inUso &&
                        artOpenSbloccata(art) &&
                        (art.openSkillCooldown?.ready ?? true)
                    ? () => usaSkillOpenMostro(artIndex)
                    : null,
                icon: const Icon(Icons.flash_on),
                label: const Text('Usa Skill Open'),
              ),
              Text(
                !(art.openSkillCooldown?.ready ?? true)
                    ? 'Recupero: ${art.openSkillCooldown!.remaining} ${art.openSkillCooldown!.unit}.'
                    : art.openAttiva
                    ? 'Skill pronta, potenziata dalla propria Open.'
                    : 'Skill pronta nella forma base, anche durante altre Open.',
              ),
            ],
            structuredCooldownEditor(
              cooldown: art.openSkillCooldown,
              storageId: 'art_${artIndex}_open_skill',
              onChanged: (value) {
                setState(() => art.openSkillCooldown = value);
              },
            ),
            structuredEffectsEditor(
              effects: art.openSkillEffects,
              freeText: art.openSkill,
              storageId: 'art_${artIndex}_open_skill',
              onChanged: invalidateDerivedDataCaches,
            ),
            campoModello(
              fieldKey: ValueKey('art_${artIndex}_open_buff_type'),
              label: t('Tipo Open Buff', 'Open Buff type'),
              initialValue: art.openBuffType,
              onChanged: (value) => art.openBuffType = value,
            ),
            structuredCooldownEditor(
              cooldown: art.openBuffCooldown,
              storageId: 'art_${artIndex}_open_buff',
              onChanged: (value) {
                setState(() => art.openBuffCooldown = value);
              },
            ),
            structuredEffectsEditor(
              effects: art.openBuffEffects,
              freeText: art.openBuff,
              storageId: 'art_${artIndex}_open_buff',
              onChanged: invalidateDerivedDataCaches,
            ),
            const SizedBox(height: 12),
            ValueListenableBuilder<bool>(
              valueListenable: artActivationAvailableListenable(artIndex),
              builder: (context, activationAvailable, child) =>
                  ElevatedButton.icon(
                    onPressed:
                        unlocked && (art.openAttiva || activationAvailable)
                        ? () => usaOpenArt(artIndex)
                        : null,
                    icon: Icon(
                      art.openAttiva
                          ? Icons.lock_open
                          : activationAvailable
                          ? Icons.auto_awesome
                          : Icons.lock_outline,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: art.openAttiva
                          ? tertiaryColor
                          : secondaryColor,
                      foregroundColor: art.openAttiva
                          ? Colors.black
                          : Colors.white,
                      minimumSize: const Size.fromHeight(46),
                    ),
                    label: Text(
                      art.openAttiva
                          ? t('Open Art Attiva', 'Art Open Active')
                          : activationAvailable
                          ? t('Usa Open Art', 'Use Art Open')
                          : t('Art bloccata', 'Art locked'),
                    ),
                  ),
            ),
            if (activeBonuses.isNotEmpty) ...[
              const SizedBox(height: 10),
              smallInfoText(
                activeBonuses.entries
                    .map(
                      (entry) =>
                          '@${entry.key} ${entry.value >= 0 ? '+' : ''}${entry.value}',
                    )
                    .join('   '),
                color: tertiaryColor,
              ),
            ],
          ],
        ),
      ),
    );
  }

  void cambiaSbloccoArt(int artIndex, bool sbloccata) {
    if (artIndex < 0 || artIndex >= arti.length) return;
    if (sbloccata && !fallenEyeArtAllowed(artIndex)) {
      risultato =
          'La rarità di questo Occhio non permette ancora di usare questa Art.';
      notifyDiceResultChanged();
      return;
    }

    final art = arti[artIndex];
    if (art.sbloccata == sbloccata) return;

    final openEraAttiva =
        art.sbloccata && art.openAttiva && artOpenSbloccata(art);
    for (final skill in art.skills) {
      if (skill.livello <= 0) continue;
      final livello = artSkillBonusLevel(skill);
      applicaBonusArtSkillAttuali(
        skill,
        sbloccata ? livello : -livello,
        notifyHiddenEyeCards: false,
      );
      rimarginaHpDaAumentoResilienza(
        artSkillQuickResilienzaBonusAtLevel(skill, livello) *
            (sbloccata ? 1 : -1),
      );
    }

    if (!sbloccata && openEraAttiva) {
      rimarginaHpDaAumentoResilienza(-artOpenQuickResilienzaBonus(art));
    }

    art.sbloccata = sbloccata;
    if (sbloccata) ensureArtIntegrityValue(artIndex);
    if (!artOpenSbloccata(art)) art.openAttiva = false;
    risultato = sbloccata
        ? '${art.nome}: Art sbloccata.'
        : '${art.nome}: Art bloccata.';
    aggiungiLog(risultato);

    invalidateDerivedDataCaches(notifyHiddenEyeCards: false);
    scheduleHiddenEyeDerivedCardsRefresh();
    notifyArtUnlockedChanged(artIndex);
    notifyDiceResultChanged();

    if (sbloccata) notifyArtIntegrityChanged(artIndex);

    programmaSalvataggio(invalidateCaches: false);
  }

  Widget artLockedPanel(int artIndex) {
    final color = artAccentColor(artIndex);
    final art = arti[artIndex];

    return functionAnchor(
      'art_$artIndex',
      gothicPanel(
        borderColor: color.withValues(alpha: 0.55),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.lock_outline, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${t('Art bloccata', 'Locked Art')} ${artIndex + 1}',
                    style: TextStyle(
                      color: color,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            smallInfoText(
              t(
                '${art.nome} è pronta ma non ancora sbloccata.',
                '${art.nome} is ready but not unlocked yet.',
              ),
              color: tertiaryColor,
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => cambiaSbloccoArt(artIndex, true),
              icon: const Icon(Icons.lock_open),
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                foregroundColor: color.computeLuminance() > 0.45
                    ? Colors.black
                    : Colors.white,
                minimumSize: const Size.fromHeight(46),
              ),
              label: Text(t('Sblocca Art', 'Unlock Art')),
            ),
          ],
        ),
      ),
    );
  }

  void aggiornaTipoArt(int artIndex, String value) {
    if (artIndex < 0 || artIndex >= arti.length) return;

    final art = arti[artIndex];
    final oldLevels = art.skills
        .map((skill) => artSkillBonusLevel(skill))
        .toList();
    final openEraAttiva = art.openAttiva && artOpenSbloccata(art);

    art.tipo = value;

    for (int i = 0; i < art.skills.length; i++) {
      final skill = art.skills[i];
      final newLevel = artSkillBonusLevel(skill);
      final diff = newLevel - oldLevels[i];
      if (diff != 0 && art.sbloccata && art.inUso) {
        applicaBonusArtSkillAttuali(skill, diff);
        rimarginaHpDaAumentoResilienza(
          artSkillQuickResilienzaBonusAtLevel(skill, newLevel) -
              artSkillQuickResilienzaBonusAtLevel(skill, oldLevels[i]),
        );
      }
    }

    if (openEraAttiva && !artOpenSbloccata(art)) {
      if (art.sbloccata) {
        rimarginaHpDaAumentoResilienza(-artOpenQuickResilienzaBonus(art));
      }
      art.openAttiva = false;
    }
  }

  Widget artDataPanel(int artIndex) {
    final color = artAccentColor(artIndex);
    final art = arti[artIndex];
    final maxLevel = artMaxLevel(art);

    return functionAnchor(
      'art_$artIndex',
      gothicPanel(
        borderColor: color,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    '${t('Art', 'Art')} ${artIndex + 1}',
                    style: TextStyle(
                      color: color,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.end,
                  children: [
                    IconButton(
                      tooltip: t('Copia / invia Art', 'Copy / send Art'),
                      onPressed: () => mostraDialogCopiaArt(art),
                      icon: Icon(Icons.send, color: primaryColor),
                    ),
                    IconButton(
                      tooltip: t('Blocca Art', 'Lock Art'),
                      onPressed: () => cambiaSbloccoArt(artIndex, false),
                      icon: Icon(Icons.lock_outline, color: color),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            AnimatedBuilder(
              animation: artSkillLevelsListenable(artIndex),
              builder: (context, child) {
                final updatedCommonLevel = artLivelloComune(art);
                final updatedOpenUnlocked = artOpenSbloccata(art);
                return Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    artStatusPill(
                      label:
                          '${t('Livello comune', 'Shared level')} ${artLevelRoman(updatedCommonLevel)}/${artLevelRoman(maxLevel)}',
                      color: updatedCommonLevel >= maxLevel
                          ? tertiaryColor
                          : color,
                      icon: Icons.account_tree,
                    ),
                    artStatusPill(
                      label: updatedOpenUnlocked
                          ? art.openAttiva
                                ? t('Open attiva', 'Open active')
                                : t('Open pronta', 'Open ready')
                          : t('Open bloccata', 'Open locked'),
                      color: updatedOpenUnlocked
                          ? (art.openAttiva ? tertiaryColor : color)
                          : Colors.grey,
                      icon: updatedOpenUnlocked
                          ? (art.openAttiva
                                ? Icons.flash_on
                                : Icons.auto_awesome)
                          : Icons.lock_outline,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            if (artIndex == 0)
              smallInfoText(
                t(
                  'La prima Art è quella collegata ai tre Titoli del Fato automatici.',
                  'The first Art is the one linked to the three automatic Fate Titles.',
                ),
                color: tertiaryColor,
              ),
            const SizedBox(height: 12),
            smallInfoText(
              t(
                'Art: potere, stile o sistema principale del personaggio. Contiene evoluzioni, modificatori, Skill e Open collegate.',
                'Art: the character’s main power, style or system. It contains evolutions, modifiers, Skills and linked Opens.',
              ),
              color: Colors.grey.shade300,
            ),
            const SizedBox(height: 8),
            campoModello(
              fieldKey: ValueKey('art_${artIndex}_name'),
              label: t('Nome Art', 'Art Name'),
              initialValue: art.nome,
              liveRefresh: true,
              onChanged: (value) {
                art.nome = value;
                invalidateDerivedDataCaches();
              },
            ),
            const SizedBox(height: 12),
            campoModello(
              fieldKey: ValueKey('art_${artIndex}_type'),
              label: t('Tipo Art', 'Art Type'),
              initialValue: art.tipo,
              onChanged: (value) => aggiornaTipoArt(artIndex, value),
              liveRefresh: true,
            ),
            const SizedBox(height: 12),
            campoModello(
              fieldKey: ValueKey('art_${artIndex}_description'),
              label: t('Descrizione Art', 'Art Description'),
              initialValue: art.descrizione,
              onChanged: (value) => art.descrizione = value,
              maxLines: 4,
            ),
            const SizedBox(height: 12),
            artOpenPanel(artIndex),
            const SizedBox(height: 8),
            artQuickCommandChips(art),
          ],
        ),
      ),
    );
  }

  String artFateThresholdText(int artIndex, int skillIndex) {
    if (artIndex != 0) return '';
    if (skillIndex == 0) {
      return t(
        'Soglia Fato: questa Skill crea il primo Titolo del Fato quando arriva al livello 1.',
        'Fate threshold: this Skill creates the first Fate Title when it reaches level 1.',
      );
    }
    if (skillIndex == 1) {
      return t(
        'Soglia Fato: questa Skill crea il secondo Titolo del Fato quando arriva al livello 2.',
        'Fate threshold: this Skill creates the second Fate Title when it reaches level 2.',
      );
    }
    return t(
      'Soglia Fato: questa Skill crea il terzo Titolo del Fato quando arriva al livello 3.',
      'Fate threshold: this Skill creates the third Fate Title when it reaches level 3.',
    );
  }

  void aggiornaCostoAutomaticoArtSkill(
    int artIndex,
    int skillIndex,
    int level,
    bool enabled,
  ) {
    final skill = arti[artIndex].skills[skillIndex];
    skill.oculumLimitiManualiPerLivello[level - 1] = !enabled;
    if (enabled) {
      skill.aggiornaLimitiOculumDalTestoPerLivello(
        level,
        skill.testoEvoluzione(level),
      );
    }
    notifyArtSkillUiChanged(artIndex, skillIndex);
    programmaSalvataggio();
  }

  void aggiornaTestoEvoluzioneArtSkill(
    int artIndex,
    int skillIndex,
    int level,
    String value,
  ) {
    final skill = arti[artIndex].skills[skillIndex];
    final normalized = value.trim().isEmpty ? '???' : value;
    switch (level) {
      case 1:
        skill.evo1 = normalized;
      case 2:
        skill.evo2 = normalized;
      case 3:
        skill.evo3 = normalized;
      case 4:
        skill.evo4 = normalized;
      case 5:
        skill.evo5 = normalized;
    }
    if (skill.aggiornaLimitiOculumDalTestoPerLivello(level, value)) {
      notifyArtSkillUiChanged(artIndex, skillIndex);
    }
  }

  void aggiornaLimitiOculumArtSkill(
    int artIndex,
    int skillIndex,
    int level, {
    int? minimum,
    int? maximum,
  }) {
    final skill = arti[artIndex].skills[skillIndex];
    skill.impostaLimitiOculumPerLivello(
      level,
      minimo: minimum ?? skill.oculumMinimoPerLivello(level),
      massimo: maximum ?? skill.oculumMassimoPerLivello(level),
    );
    notifyArtSkillUiChanged(artIndex, skillIndex);
  }

  void aggiornaCostoOculumDisabilitatoArtSkill(
    int artIndex,
    int skillIndex,
    int level,
    bool disabled,
  ) {
    final skill = arti[artIndex].skills[skillIndex];
    skill.impostaCostoOculumDisabilitato(level, disabled);
    notifyArtSkillUiChanged(artIndex, skillIndex);
    recordArtSkillOculumProgress(artIndex, skillIndex);
    programmaSalvataggio();
  }

  void aggiornaAumentoMassimoOculumArtSkill(
    int artIndex,
    int skillIndex,
    int level,
    bool enabled,
  ) {
    final skill = arti[artIndex].skills[skillIndex];
    skill.impostaAumentoMassimoOculumAttivo(level, enabled);
    notifyArtSkillUiChanged(artIndex, skillIndex);
    recordArtSkillOculumProgress(artIndex, skillIndex);
    programmaSalvataggio(invalidateCaches: false);
  }

  void aggiornaRisorsaCostoArtSkill(
    int artIndex,
    int skillIndex,
    int level,
    String resource,
  ) {
    final skill = arti[artIndex].skills[skillIndex];
    skill.impostaRisorsaCostoPerLivello(level, resource);
    notifyArtSkillUiChanged(artIndex, skillIndex);
    recordArtSkillOculumProgress(artIndex, skillIndex);
    programmaSalvataggio(invalidateCaches: false);
  }

  Widget artStructuredEvolutionEditors({
    required ArtSkill skill,
    required int artIndex,
    required int skillIndex,
    required int level,
    required String freeText,
  }) {
    final index = level - 1;
    return Column(
      children: [
        combatPlacementTypeEditor(
          fieldKey: ValueKey(
            'art_${artIndex}_skill_${skillIndex}_level_${level}_type',
          ),
          label: t('Tipo della forma Art', 'Art form type'),
          initialValue: skill.tipoPerLivello(level),
          helper: t(
            'Esempio: Ghiaccio, Fuoco, Fisico',
            'Example: Ice, Fire, Physical',
          ),
          onChanged: (value) {
            skill.tipiPerLivello[index] = value;
            notifyArtSkillUiChanged(artIndex, skillIndex);
            programmaSalvataggio(invalidateCaches: false);
          },
        ),
        structuredCooldownEditor(
          cooldown: skill.cooldownPerLivello[index],
          storageId: 'art_${artIndex}_skill_${skillIndex}_level_$level',
          onChanged: (value) {
            skill.cooldownPerLivello[index] = value;
            notifyArtSkillUiChanged(artIndex, skillIndex);
          },
        ),
        structuredEffectsEditor(
          effects: skill.effettiEvoluzione(level),

          previousEffects: level > 1
              ? skill.effettiEvoluzione(level - 1)
              : null,
          freeText: freeText,
          storageId: 'art_${artIndex}_skill_${skillIndex}_level_$level',
          onChanged: () {
            notifyArtSkillUiChanged(artIndex, skillIndex);
            invalidateDerivedDataCaches();
          },
        ),
        progressionRequirementsEditor(
          skill.unlockRequirementsPerLevel[index],
          storageId: 'art_${artIndex}_${skillIndex}_$level',
        ),
      ],
    );
  }

  Widget artSkillEditorTile(int artIndex, int skillIndex) {
    return ValueListenableBuilder<int>(
      valueListenable: artSkillUiListenable(artIndex, skillIndex),
      builder: (context, revision, child) {
        return _artSkillEditorTileContent(artIndex, skillIndex);
      },
    );
  }

  Widget _artSkillEditorTileContent(int artIndex, int skillIndex) {
    final art = arti[artIndex];
    final skill = art.skills[skillIndex];
    final color = artAccentColor(artIndex);
    final level = artSkillBonusLevel(skill);
    final maxLevel = artMaxLevel(art);
    final activeText = artSkillActiveLevelText(skill).trim();
    final skillName = skill.nome.trim().isEmpty
        ? '${t('Skill', 'Skill')} ${skillIndex + 1}'
        : skill.nome.trim();
    final displayedOculumLevel = level > 0 ? level : 1;
    final displayedOculumMinimum = skill.oculumMinimoPerLivello(
      displayedOculumLevel,
    );
    final displayedOculumMaximum = skill.oculumMassimoPerLivello(
      displayedOculumLevel,
    );
    final displayedCostResource = effectiveArtCostResource(
      art,
      skill,
      displayedOculumLevel,
    );
    final displayedCostResourceLabel = oculumArtSkillCostResourceLabel(
      displayedCostResource,
      english: linguaInglese,
    );
    final hasNumericBonus =
        skill.resilienza != 0 ||
        skill.volonta != 0 ||
        skill.materia != 0 ||
        skill.oculum != 0 ||
        skill.danni != 0 ||
        skill.difesa != 0;
    final initiallyExpanded =
        _expandedFunctionSections.contains(
          'art_${artIndex}_skill_$skillIndex',
        ) ||
        _expandedFunctionSections.contains('art_$artIndex');
    final fateText = artFateThresholdText(artIndex, skillIndex);

    return functionAnchor(
      'art_${artIndex}_skill_$skillIndex',
      abilityColorFrame(
        cost: displayedCostResource,
        benefitText: skill.resilienza > 0
            ? 'resilienza'
            : skill.volonta > 0
            ? 'volonta'
            : skill.materia > 0
            ? 'materia'
            : skill.oculum > 0
            ? 'oculum'
            : '',
        effects: skill.effettiEvoluzione(displayedOculumLevel),
        padding: EdgeInsets.zero,
        margin: const EdgeInsets.only(bottom: 10),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: sheetExpansionKey('art_${artIndex}_skill_$skillIndex'),
            initiallyExpanded: initiallyExpanded,
            maintainState: true,
            tilePadding: const EdgeInsets.fromLTRB(10, 2, 8, 2),
            childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            iconColor: level > 0 ? tertiaryColor : color,
            collapsedIconColor: level > 0 ? tertiaryColor : color,
            leading: Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: (level > 0 ? tertiaryColor : color).withValues(
                  alpha: level > 0 ? 0.18 : 0.10,
                ),
                border: Border.all(
                  color: level > 0
                      ? tertiaryColor
                      : color.withValues(alpha: 0.65),
                ),
              ),
              child: Text(
                level <= 0 ? '${skillIndex + 1}' : artLevelRoman(level),
                style: TextStyle(
                  color: level > 0 ? tertiaryColor : color,
                  fontWeight: FontWeight.w900,
                  fontSize: 12,
                ),
              ),
            ),
            title: Text(
              cleanUiText(
                '$skillName '
                '($displayedOculumMinimum/$displayedOculumMaximum)',
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: abilityBenefitColor(
                  skill.effettiEvoluzione(displayedOculumLevel),
                  fallback: skill.resilienza > 0
                      ? 'resilienza'
                      : skill.volonta > 0
                      ? 'volonta'
                      : skill.materia > 0
                      ? 'materia'
                      : skill.oculum > 0
                      ? 'oculum'
                      : '',
                ),
                fontWeight: FontWeight.w900,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                additionalCostsEditor(
                  costs:
                      skill.additionalCostsPerLevel[displayedOculumLevel - 1],
                  storageId:
                      'art_${artIndex}_${skillIndex}_$displayedOculumLevel',
                  primaryResource: displayedCostResource,
                  onChanged: () {},
                ),

                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    artStatusPill(
                      label:
                          '${t('Livello', 'Level')} ${artLevelRoman(level)}/${artLevelRoman(maxLevel)}',
                      color: level > 0 ? tertiaryColor : Colors.grey,
                      icon: level > 0
                          ? Icons.auto_awesome
                          : Icons.radio_button_unchecked,
                    ),
                    artStatusPill(
                      label: displayedCostResource == 'nessuna'
                          ? displayedCostResourceLabel
                          : '$displayedCostResourceLabel '
                                '$displayedOculumMinimum/$displayedOculumMaximum',
                      color: primaryColor,
                      icon: displayedCostResource == 'nessuna'
                          ? Icons.money_off
                          : Icons.visibility,
                    ),
                    if (hasNumericBonus)
                      artStatusPill(
                        label: t('Bonus attivi', 'Active bonuses'),
                        color: primaryColor,
                        icon: Icons.add_chart,
                      ),
                    if (activeText.isNotEmpty)
                      artStatusPill(
                        label: t('Forma pronta', 'Form ready'),
                        color: color,
                        icon: Icons.bolt,
                      ),
                  ],
                ),
                if (activeText.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    cleanUiText(activeText),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.grey.shade300,
                      fontSize: 11.5,
                      height: 1.18,
                    ),
                  ),
                ],
              ],
            ),
            children: [
              campoModello(
                label: t('Nome Skill', 'Skill Name'),
                initialValue: skill.nome,
                onChanged: (value) {
                  skill.nome = value;
                },
              ),
              const SizedBox(height: 10),
              Text(
                t('Attiva Skill al livello', 'Activate Skill at level'),
                style: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              skillLevelSelector(
                artIndex: artIndex,
                skillIndex: skillIndex,
                livelloAttuale: level,
              ),
              if (level > 0 &&
                  !skill.tipoPerLivello(level).toLowerCase().contains('passiv'))
                OutlinedButton.icon(
                  onPressed: () => unawaited(
                    impostaLivelloSkillArt(
                      artIndex: artIndex,
                      skillIndex: skillIndex,
                      nuovoLivello: level,
                      riutilizza: true,
                    ),
                  ),
                  icon: const Icon(Icons.play_arrow),
                  label: Text(
                    t('Usa di nuovo la forma attiva', 'Use active form again'),
                  ),
                ),
              if (level > 0 &&
                  skill.activeTurnsRemaining > 0 &&
                  !skill.tipoPerLivello(level).toLowerCase().contains('passiv'))
                smallInfoText(
                  'Attiva: ${skill.activeTurnsRemaining} turni rimanenti. Alla scadenza torna al livello 0.',
                ),
              if (fateText.isNotEmpty) ...[
                const SizedBox(height: 8),
                smallInfoText(fateText, color: tertiaryColor),
              ],
              const SizedBox(height: 14),
              Text(
                t('Evoluzioni', 'Evolutions'),
                style: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 10),
              evolutionFrame(
                livello: 'I',
                value: skill.evo1,
                active: level == 1,
                textFieldKey: ValueKey(
                  'art_${artIndex}_skill_${skillIndex}_evo_1',
                ),
                automaticCost: !skill.oculumLimitiManualiPerLivello[0],
                onAutomaticCostChanged: (value) =>
                    aggiornaCostoAutomaticoArtSkill(
                      artIndex,
                      skillIndex,
                      1,
                      value,
                    ),
                oculumMinimum: skill.oculumMinimoPerLivello(1),
                oculumMaximum: skill.oculumMassimoPerLivello(1),
                onChanged: (value) => aggiornaTestoEvoluzioneArtSkill(
                  artIndex,
                  skillIndex,
                  1,
                  value,
                ),
                onOculumMinimumChanged: (value) => aggiornaLimitiOculumArtSkill(
                  artIndex,
                  skillIndex,
                  1,
                  minimum: value,
                ),
                onOculumMaximumChanged: (value) => aggiornaLimitiOculumArtSkill(
                  artIndex,
                  skillIndex,
                  1,
                  maximum: value,
                ),
                oculumCostDisabled: skill.costoOculumDisabilitato(1),
                onOculumCostDisabledChanged: (value) =>
                    aggiornaCostoOculumDisabilitatoArtSkill(
                      artIndex,
                      skillIndex,
                      1,
                      value,
                    ),
                costResource: effectiveArtCostResource(art, skill, 1),
                onCostResourceChanged: (value) => aggiornaRisorsaCostoArtSkill(
                  artIndex,
                  skillIndex,
                  1,
                  value,
                ),
                masteryGrowthEnabled: skill.aumentoMassimoOculumAttivo(1),
                onMasteryGrowthEnabledChanged: (value) =>
                    aggiornaAumentoMassimoOculumArtSkill(
                      artIndex,
                      skillIndex,
                      1,
                      value,
                    ),
                structuredEffects: artStructuredEvolutionEditors(
                  skill: skill,
                  artIndex: artIndex,
                  skillIndex: skillIndex,
                  level: 1,
                  freeText: skill.evo1,
                ),
                colore: primaryColor,
              ),
              evolutionFrame(
                livello: 'II',
                value: skill.evo2,
                active: level == 2,
                textFieldKey: ValueKey(
                  'art_${artIndex}_skill_${skillIndex}_evo_2',
                ),
                automaticCost: !skill.oculumLimitiManualiPerLivello[1],
                onAutomaticCostChanged: (value) =>
                    aggiornaCostoAutomaticoArtSkill(
                      artIndex,
                      skillIndex,
                      2,
                      value,
                    ),
                oculumMinimum: skill.oculumMinimoPerLivello(2),
                oculumMaximum: skill.oculumMassimoPerLivello(2),
                onChanged: (value) => aggiornaTestoEvoluzioneArtSkill(
                  artIndex,
                  skillIndex,
                  2,
                  value,
                ),
                onOculumMinimumChanged: (value) => aggiornaLimitiOculumArtSkill(
                  artIndex,
                  skillIndex,
                  2,
                  minimum: value,
                ),
                onOculumMaximumChanged: (value) => aggiornaLimitiOculumArtSkill(
                  artIndex,
                  skillIndex,
                  2,
                  maximum: value,
                ),
                oculumCostDisabled: skill.costoOculumDisabilitato(2),
                onOculumCostDisabledChanged: (value) =>
                    aggiornaCostoOculumDisabilitatoArtSkill(
                      artIndex,
                      skillIndex,
                      2,
                      value,
                    ),
                costResource: effectiveArtCostResource(art, skill, 2),
                onCostResourceChanged: (value) => aggiornaRisorsaCostoArtSkill(
                  artIndex,
                  skillIndex,
                  2,
                  value,
                ),
                masteryGrowthEnabled: skill.aumentoMassimoOculumAttivo(2),
                onMasteryGrowthEnabledChanged: (value) =>
                    aggiornaAumentoMassimoOculumArtSkill(
                      artIndex,
                      skillIndex,
                      2,
                      value,
                    ),
                structuredEffects: artStructuredEvolutionEditors(
                  skill: skill,
                  artIndex: artIndex,
                  skillIndex: skillIndex,
                  level: 2,
                  freeText: skill.evo2,
                ),
                colore: tertiaryColor,
              ),
              evolutionFrame(
                livello: 'III',
                value: skill.evo3,
                active: level == 3,
                textFieldKey: ValueKey(
                  'art_${artIndex}_skill_${skillIndex}_evo_3',
                ),
                automaticCost: !skill.oculumLimitiManualiPerLivello[2],
                onAutomaticCostChanged: (value) =>
                    aggiornaCostoAutomaticoArtSkill(
                      artIndex,
                      skillIndex,
                      3,
                      value,
                    ),
                oculumMinimum: skill.oculumMinimoPerLivello(3),
                oculumMaximum: skill.oculumMassimoPerLivello(3),
                onChanged: (value) => aggiornaTestoEvoluzioneArtSkill(
                  artIndex,
                  skillIndex,
                  3,
                  value,
                ),
                onOculumMinimumChanged: (value) => aggiornaLimitiOculumArtSkill(
                  artIndex,
                  skillIndex,
                  3,
                  minimum: value,
                ),
                onOculumMaximumChanged: (value) => aggiornaLimitiOculumArtSkill(
                  artIndex,
                  skillIndex,
                  3,
                  maximum: value,
                ),
                oculumCostDisabled: skill.costoOculumDisabilitato(3),
                onOculumCostDisabledChanged: (value) =>
                    aggiornaCostoOculumDisabilitatoArtSkill(
                      artIndex,
                      skillIndex,
                      3,
                      value,
                    ),
                costResource: effectiveArtCostResource(art, skill, 3),
                onCostResourceChanged: (value) => aggiornaRisorsaCostoArtSkill(
                  artIndex,
                  skillIndex,
                  3,
                  value,
                ),
                masteryGrowthEnabled: skill.aumentoMassimoOculumAttivo(3),
                onMasteryGrowthEnabledChanged: (value) =>
                    aggiornaAumentoMassimoOculumArtSkill(
                      artIndex,
                      skillIndex,
                      3,
                      value,
                    ),
                structuredEffects: artStructuredEvolutionEditors(
                  skill: skill,
                  artIndex: artIndex,
                  skillIndex: skillIndex,
                  level: 3,
                  freeText: skill.evo3,
                ),
                colore: secondaryColor,
              ),
              if (isDefiledArt(art)) ...[
                evolutionFrame(
                  livello: 'IV',
                  value: skill.evo4,
                  active: level == 4,
                  textFieldKey: ValueKey(
                    'art_${artIndex}_skill_${skillIndex}_evo_4',
                  ),
                  automaticCost: !skill.oculumLimitiManualiPerLivello[3],
                  onAutomaticCostChanged: (value) =>
                      aggiornaCostoAutomaticoArtSkill(
                        artIndex,
                        skillIndex,
                        4,
                        value,
                      ),
                  oculumMinimum: skill.oculumMinimoPerLivello(4),
                  oculumMaximum: skill.oculumMassimoPerLivello(4),
                  onChanged: (value) => aggiornaTestoEvoluzioneArtSkill(
                    artIndex,
                    skillIndex,
                    4,
                    value,
                  ),
                  onOculumMinimumChanged: (value) =>
                      aggiornaLimitiOculumArtSkill(
                        artIndex,
                        skillIndex,
                        4,
                        minimum: value,
                      ),
                  onOculumMaximumChanged: (value) =>
                      aggiornaLimitiOculumArtSkill(
                        artIndex,
                        skillIndex,
                        4,
                        maximum: value,
                      ),
                  oculumCostDisabled: skill.costoOculumDisabilitato(4),
                  onOculumCostDisabledChanged: (value) =>
                      aggiornaCostoOculumDisabilitatoArtSkill(
                        artIndex,
                        skillIndex,
                        4,
                        value,
                      ),
                  costResource: effectiveArtCostResource(art, skill, 4),
                  onCostResourceChanged: (value) =>
                      aggiornaRisorsaCostoArtSkill(
                        artIndex,
                        skillIndex,
                        4,
                        value,
                      ),
                  masteryGrowthEnabled: skill.aumentoMassimoOculumAttivo(4),
                  onMasteryGrowthEnabledChanged: (value) =>
                      aggiornaAumentoMassimoOculumArtSkill(
                        artIndex,
                        skillIndex,
                        4,
                        value,
                      ),
                  structuredEffects: artStructuredEvolutionEditors(
                    skill: skill,
                    artIndex: artIndex,
                    skillIndex: skillIndex,
                    level: 4,
                    freeText: skill.evo4,
                  ),
                  colore: primaryColor,
                ),
                evolutionFrame(
                  livello: 'V',
                  value: skill.evo5,
                  active: level == 5,
                  textFieldKey: ValueKey(
                    'art_${artIndex}_skill_${skillIndex}_evo_5',
                  ),
                  automaticCost: !skill.oculumLimitiManualiPerLivello[4],
                  onAutomaticCostChanged: (value) =>
                      aggiornaCostoAutomaticoArtSkill(
                        artIndex,
                        skillIndex,
                        5,
                        value,
                      ),
                  oculumMinimum: skill.oculumMinimoPerLivello(5),
                  oculumMaximum: skill.oculumMassimoPerLivello(5),
                  onChanged: (value) => aggiornaTestoEvoluzioneArtSkill(
                    artIndex,
                    skillIndex,
                    5,
                    value,
                  ),
                  onOculumMinimumChanged: (value) =>
                      aggiornaLimitiOculumArtSkill(
                        artIndex,
                        skillIndex,
                        5,
                        minimum: value,
                      ),
                  onOculumMaximumChanged: (value) =>
                      aggiornaLimitiOculumArtSkill(
                        artIndex,
                        skillIndex,
                        5,
                        maximum: value,
                      ),
                  oculumCostDisabled: skill.costoOculumDisabilitato(5),
                  onOculumCostDisabledChanged: (value) =>
                      aggiornaCostoOculumDisabilitatoArtSkill(
                        artIndex,
                        skillIndex,
                        5,
                        value,
                      ),
                  costResource: effectiveArtCostResource(art, skill, 5),
                  onCostResourceChanged: (value) =>
                      aggiornaRisorsaCostoArtSkill(
                        artIndex,
                        skillIndex,
                        5,
                        value,
                      ),
                  masteryGrowthEnabled: skill.aumentoMassimoOculumAttivo(5),
                  onMasteryGrowthEnabledChanged: (value) =>
                      aggiornaAumentoMassimoOculumArtSkill(
                        artIndex,
                        skillIndex,
                        5,
                        value,
                      ),
                  structuredEffects: artStructuredEvolutionEditors(
                    skill: skill,
                    artIndex: artIndex,
                    skillIndex: skillIndex,
                    level: 5,
                    freeText: skill.evo5,
                  ),
                  colore: tertiaryColor,
                ),
              ],
              const SizedBox(height: 12),
              artSkillBonusFields(skill),
            ],
          ),
        ),
      ),
    );
  }

  Widget artFormsPanel(int artIndex) {
    final color = artAccentColor(artIndex);
    final art = arti[artIndex];

    return gothicPanel(
      borderColor: color.withValues(alpha: 0.78),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.account_tree, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t('Skill / Forme evolutive', 'Evolving Skills / Forms'),
                  style: TextStyle(
                    color: color,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              AnimatedBuilder(
                animation: artSkillLevelsListenable(artIndex),
                builder: (context, child) => artStatusPill(
                  label:
                      '${art.skills.where((skill) => artSkillBonusLevel(skill) > 0).length}/${art.skills.length}',
                  color: tertiaryColor,
                  icon: Icons.auto_awesome,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          smallInfoText(
            t(
              'Apri solo la Skill che vuoi modificare. La riga mostra livello, forma attiva e bonus prima di entrare nell editor.',
              'Open only the Skill you want to edit. Each row shows level, active form and bonuses before entering the editor.',
            ),
            color: tertiaryColor,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => showAbilityCatalogue(destination: art),
            icon: const Icon(Icons.library_add),
            label: const Text('Scegli abilità dal catalogo'),
          ),
          for (int skillIndex = 0; skillIndex < art.skills.length; skillIndex++)
            artSkillEditorTile(artIndex, skillIndex),
        ],
      ),
    );
  }

  Widget skillsOpenPanel() {
    return gothicPanel(
      borderColor: eyePupilGlowColor,
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        key: sheetExpansionKey('skills_open'),
        leading: Icon(Icons.auto_awesome, color: eyePupilGlowColor),
        title: const Text('Open'),
        subtitle: Text(
          t('Attivazioni e Skill Open', 'Activations and Open Skills'),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          Builder(
            builder: (_) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                smallInfoText(
                  t(
                    'Modifica le Open di Art, Titoli e Titoli Item nei rispettivi editor.',
                    'Edit Art, Title and Item Title Opens in their respective editors.',
                  ),
                ),
                for (final role in const [
                  OculumCombatAbilityRole.attack,
                  OculumCombatAbilityRole.support,
                ])
                  ...statOpenActionWidgets(role, select: (action) => action()),
                combatAbilityQuickBar(onlyOpens: true),
                if (skills.any(isWrittenOpenSkill))
                  freeSkillsPanel(onlyOpens: true),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget skillsPage() {
    return responsivePageList(
      pageKey: 'skills',
      maxColumns: 1,
      minColumnWidth: 340,
      fullWidthIndexes: const <int>{0},
      children: [
        functionAnchor(
          'skills_root',
          Row(
            children: [
              Expanded(child: sectionTitle(t('Skill', 'Skills'))),
              conditionImpactIndicator(target: OculumConditionTarget.skill),
            ],
          ),
        ),
        _LocalAbilityReview(home: this, arts: false),
        OutlinedButton.icon(
          onPressed: showAbilityCatalogue,
          icon: const Icon(Icons.library_add),
          label: const Text('Scegli abilità dal catalogo'),
        ),
        skillsOpenPanel(),
        freeSkillsPanel(),
      ],
    );
  }

  Widget artOverviewPanel() {
    final intro = gothicPanel(
      borderColor: tertiaryColor,
      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 12),
      child: smallInfoText(
        t(
          'Art in uso e Art incorporate. Il tipo riconosciuto determina cambio, costi e bonus; le descrizioni originali restano modificabili.',
          'Active and incorporated Arts. Recognized type determines switching, costs and bonuses; original descriptions remain editable.',
        ),
        color: tertiaryColor,
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 820) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [intro, fateTitlesExplanationPanel()],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: intro),
            const SizedBox(width: 10),
            Expanded(child: fateTitlesExplanationPanel()),
          ],
        );
      },
    );
  }

  Widget artDashboardPanel(int artIndex) {
    return ValueListenableBuilder<bool>(
      valueListenable: artUnlockedListenable(artIndex),
      builder: (context, unlocked, child) =>
          _artDashboardPanelContent(artIndex),
    );
  }

  Widget _artDashboardPanelContent(int artIndex) {
    if (!arti[artIndex].sbloccata) return artLockedPanel(artIndex);
    if (arti[artIndex].riteGrimoire != null) {
      return riteGrimoirePanel(arti[artIndex]);
    }
    if (oculumIsMonsterWeakOpen(arti[artIndex])) return artOpenPanel(artIndex);

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 1040) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [artDataPanel(artIndex), artFormsPanel(artIndex)],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 5, child: artDataPanel(artIndex)),
            const SizedBox(width: 10),
            Expanded(flex: 6, child: artFormsPanel(artIndex)),
          ],
        );
      },
    );
  }

  Widget artDataPage() {
    return responsivePageList(
      pageKey: 'art',
      maxColumns: 1,
      minColumnWidth: 360,
      children: [
        functionAnchor(
          'art_root',
          Row(
            children: [
              Expanded(child: sectionTitle(t('Art', 'Arts'))),
              conditionImpactIndicator(target: OculumConditionTarget.art),
            ],
          ),
        ),
        _LocalAbilityReview(home: this, arts: true),
        artSummaryStrip(),
        artOverviewPanel(),
        for (int artIndex = 0; artIndex < arti.length; artIndex++)
          if (!arti[artIndex].incorporata) artDashboardPanel(artIndex),
        artLoadoutPanel(),
      ],
    );
  }

  // =====================================================
}
