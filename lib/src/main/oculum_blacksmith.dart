part of '../../main.dart';

int oculumBlacksmithRepairCost(InventoryItem item) =>
    max(30, 60 * item.gradoOggetto);

bool _oculumBlacksmithCanRepair(InventoryItem item) =>
    item.quantita > 0 &&
    oculumEquipmentCanWear(item) &&
    oculumEquipmentUses(item) < oculumEquipmentCapacity(item);

// Definitions and material powers are carried by the item, not regenerated on load.
int oculumBlacksmithDustCost(InventoryItem item) => min(
  12,
  max(
        readIntValue(item.craftData['blacksmithForgeCount']),
        readIntValue(item.craftData['titleReforgeCount']),
      ) +
      1,
).clamp(1, 12).toInt();
int oculumEquipmentSkillItemLevel(
  InventoryItem item,
  CharacterSkillForm form,
) => max(
  0,
  readIntValue(
    form.unlockRequirements['equipmentItemLevel'],
    fallback: item.livelloOggetto,
  ),
);
List<CharacterSkill> oculumAllEquipmentAbilities(InventoryItem item) => [
  if (item.ability != null) item.ability!,
  ...item.materialAbilities,
  ...oculumItemTitleAbilities(item),
];

OculumAuthoredMaterial? oculumBlacksmithMaterial(InventoryItem item) =>
    [...oculumAuthoredMaterials, ...oculumAdditionalCraftingMaterials]
        .where(
          (m) =>
              m.id == item.craftData['material'] ||
              oculumNormalizeText(m.name) == oculumNormalizeText(item.nome),
        )
        .firstOrNull;
int oculumBlacksmithMaterialLevel(InventoryItem item) => max(
  0,
  readIntValue(item.craftData['materialLevel'], fallback: item.livelloOggetto),
);
int oculumBlacksmithMaterialStrength(InventoryItem item) => max(
  1,
  readIntValue(
    item.craftData['materialStrength'],
    fallback:
        (max(0, readIntValue(item.craftData['materialGrade'], fallback: max(item.gradoOggetto, oculumBlacksmithMaterial(item)?.grade ?? 0))) +
                1) *
            3 +
        oculumBlacksmithMaterialLevel(item) ~/ 3,
  ),
);
int oculumBlacksmithMinimumGrams(
  InventoryItem target,
  InventoryItem material,
) => max(
  25,
  readIntValue(
    material.craftData['inlayMinimumGrams'],
    fallback: (max(.1, target.peso.isFinite ? target.peso : .1) * 1000 * .05)
        .ceil(),
  ),
);

/// New catalogue defaults: 60% at levels 0..6; successive bands shrink.
/// Existing JSON levels and explicit materialLevel edits are never replaced.
Map<String, int> oculumDefaultMaterialLevels() {
  final byId = <String, OculumAuthoredMaterial>{
    for (final m in [
      ...oculumAuthoredMaterials,
      ...oculumAdditionalCraftingMaterials,
    ])
      m.id: m,
  };
  final ordered = byId.values.toList()
    ..sort((a, b) {
      final g = a.grade.compareTo(b.grade);
      return g == 0 ? a.id.compareTo(b.id) : g;
    });
  final low = (ordered.length * .6).ceil();
  final result = <String, int>{};
  for (final (i, m) in ordered.indexed) {
    final p = i / max(1, ordered.length);
    result[m.id] = i < low
        ? i % 7
        : p < .82
        ? 7 + i % 6
        : p < .93
        ? 13 + i % 8
        : p < .98
        ? 21 + i % 10
        : 31 + i % 20;
  }
  return result;
}

bool _blacksmithVitaliumName(String name) =>
    oculumNormalizeText(name) == oculumNormalizeText(_rawVitalium);

bool _blacksmithMaterialUsable(
  InventoryItem item,
  bool Function(InventoryItem)? canUseVitalium,
) {
  if (_isVitaliumMaterial(item) || _blacksmithVitaliumName(item.nome)) {
    return _craftVitaliumGrams(item, canUseVitalium) > 0;
  }
  return oculumBlacksmithMaterial(item) != null;
}

int oculumBlacksmithAvailableGrams(
  Iterable<InventoryItem> inventory,
  InventoryItem target,
  String name, {
  bool Function(InventoryItem)? canUseVitalium,
}) {
  final key = oculumNormalizeText(name);
  final raw = _blacksmithVitaliumName(name);
  final seen = raw ? Set<InventoryItem>.identity() : null;
  var total = 0;
  for (final item in inventory) {
    if (identical(item, target) || !item.peso.isFinite) continue;
    if (raw) {
      if (seen!.add(item)) total += _craftVitaliumGrams(item, canUseVitalium);
    } else if (!_isVitaliumMaterial(item) && oculumNormalizeText(item.nome) == key) {
      total += max(0, (item.peso * 1000 * max(0, item.quantita)).round());
    }
  }
  return total;
}

({int level, int damage, int defense, int shield, int percent, String kind})
oculumBlacksmithPreview(
  InventoryItem target,
  Iterable<InventoryItem> materials,
) {
  final evolved = oculumItemTitleEvolutionReady(target);
  final percent = evolved
      ? 40
      : target.craftData['titleItem'] == true
      ? 15
      : 8;
  final strength = materials.fold<int>(
    0,
    (n, m) => n + oculumBlacksmithMaterialStrength(m),
  );
  final level = materials.fold<int>(
    target.livelloOggetto,
    (n, m) => max(n, oculumBlacksmithMaterialLevel(m)),
  );
  return (
    level: level,
    damage: target.arma
        ? max(
            1,
            ((max(0, target.bonusDanno) + strength) * percent / 100).ceil(),
          )
        : 0,
    defense: target.protegge
        ? max(
            1,
            ((max(0, target.bonusDifesa) + strength) * percent / 100).ceil(),
          )
        : 0,
    shield: target.protegge
        ? max(
            1,
            ((max(0, target.bonusScudo) + strength * 2) * percent / 100).ceil(),
          )
        : 0,
    percent: percent,
    kind: evolved
        ? 'Vero Reforge · Titolo Item evoluto'
        : target.craftData['titleItem'] == true
        ? 'Combinazione ridotta · Titolo Item non evoluto'
        : 'Combinazione minore · equipaggiamento normale',
  );
}

void oculumStrengthenOldEquipmentAbility(
  CharacterSkill skill,
  int percent,
  int oldItemLevel,
) {
  for (final form in skill.forme) {
    form.unlockRequirements.putIfAbsent(
      'equipmentItemLevel',
      () => oldItemLevel,
    );
    for (final effect in form.effettiStrutturati) {
      if (!const {
            'danno',
            'difesa',
            'scudo',
            'cura',
            'hp_temporanei',
          }.contains(effect.type) ||
          effect.mode == 'diminuzione') {
        continue;
      }
      effect.valueExpression =
          '((${effect.valueExpression})${effect.diceExpression.isNotEmpty && effect.diceDestination == 'valore' ? '+(${effect.diceExpression})' : ''})*(100+$percent)/100';
      if (effect.diceDestination == 'valore') effect.diceExpression = '';
    }
  }
}

/// Validate before spending, split exactly one item, and consume exact grams.
/// Returns the resulting item; null means neither materials nor target changed.
InventoryItem? oculumCombineEquipment(
  List<InventoryItem> inventory,
  InventoryItem target,
  List<InventoryItem> materials, {
  required String receipt,
  required int ownerPower,
  int? vitaliumGrams,
  bool Function(InventoryItem)? canUseVitalium,
}) {
  if (receipt.isEmpty ||
      !inventory.contains(target) ||
      target.quantita <= 0 ||
      !target.peso.isFinite ||
      target.peso <= 0 ||
      !oculumEquipmentCanBecomeTitle(target) ||
      materials.isEmpty) {
    return null;
  }
  final seen = (target.craftData['blacksmithReceipts'] as List? ?? [])
      .map((e) => '$e')
      .toSet();
  if (seen.contains(receipt)) return null;
  final selected = <InventoryItem>[];
  final names = <String>{};
  int gramsFor(InventoryItem item) {
    final minimum = oculumBlacksmithMinimumGrams(target, item);
    return _rawVitaliumLot(item) ? vitaliumGrams ?? minimum : minimum;
  }

  for (final item in materials) {
    if (!inventory.contains(item) ||
        identical(item, target) ||
        !names.add(oculumNormalizeText(item.nome)) ||
        !_blacksmithMaterialUsable(item, canUseVitalium)) {
      return null;
    }
    final grams = gramsFor(item);
    if (grams < oculumBlacksmithMinimumGrams(target, item) ||
        grams >
            oculumBlacksmithAvailableGrams(
              inventory,
              target,
              item.nome,
              canUseVitalium: canUseVitalium,
            )) {
      return null;
    }
    selected.add(item);
  }
  final vitalium = selected.where(_rawVitaliumLot).firstOrNull;
  if (vitaliumGrams != null && vitalium == null) return null;
  final preview = oculumBlacksmithPreview(target, selected);
  final oldLevel = target.livelloOggetto;
  final forged = InventoryItem.fromJson(
    oculumCopyJsonTree(target.toJson()) as Map<String, dynamic>,
  )..quantita = 1;
  for (final ability in oculumAllEquipmentAbilities(forged)) {
    oculumStrengthenOldEquipmentAbility(ability, preview.percent, oldLevel);
  }
  if (oculumItemTitleEvolutionReady(forged) &&
      !oculumReforgeItemTitle(forged, ownerPower: ownerPower)) {
    return null;
  }
  forged.bonusDanno += preview.damage;
  forged.bonusDifesa += preview.defense;
  forged.bonusScudo += preview.shield;
  forged.livelloOggetto = preview.level;
  forged.ability ??= oculumEquipmentAbility(
    forged.nome,
    forged.gradoOggetto,
    element: forged.elementoDanno,
  );
  final additions = <CharacterSkill>[];
  final details = <Map<String, dynamic>>[];
  var addedGrams = 0;
  for (final item in selected) {
    final material = oculumBlacksmithMaterial(item)!;
    final grams = gramsFor(item);
    addedGrams += grams;
    final level = oculumBlacksmithMaterialLevel(item);
    final strength = oculumBlacksmithMaterialStrength(item);
    details.add({
      'name': material.name,
      'material': material.id,
      'inventoryName': item.nome,
      'grams': grams,
      'level': level,
      'strength': strength,
      'effect': material.effect,
      'passive': material.passive,
      'active': material.active,
    });
    // Its only material ability is prepared healing, not the generic
    // damage/shield fallback used by materials without a scripted effect.
    if (material.id == 'vitalium_grezzo') continue;
    final type = forged.arma ? 'danno' : 'scudo';
    additions.add(
      CharacterSkill(
        nome: 'Intarsio · ${material.name}',
        tipo: 'Skill equipaggiamento',
        costo: '1 Volontà',
        cooldown: '3 turni',
        descrizione: material.effect,
        forme: [
          CharacterSkillForm(
            nome: material.name,
            tipo: forged.arma ? 'Attacco' : 'Difesa',
            livello: '$level',
            costo: '1 Volontà',
            costoStrutturato: OculumSkillCost(
              resource: 'volonta',
              amountExpression: '1',
            ),
            cooldown: '3 turni',
            cooldownStrutturato: OculumAbilityCooldown(
              amount: 3,
              startsReady: true,
            ),
            descrizione:
                '${material.effect} ${forged.arma ? '+$strength Danni al prossimo attacco' : '+${strength * 2} Scudo'}; richiede livello $level.',
            effettiStrutturati: [
              OculumStructuredEffect(
                type: type,
                valueExpression: '${forged.arma ? strength : strength * 2}',
                mode: forged.arma ? 'prossima_azione' : 'immediato',
                elementType: forged.elementoDanno,
              ),
            ],
            oculumLimitiConfiguratiManualmente: true,
          ),
        ],
      ),
    );
    final passive = oculumParseStructuredEffectsFromText(material.passive).effects;
    if (passive.isNotEmpty) {
      additions.last.forme.add(CharacterSkillForm(nome: '${material.name} · passiva', tipo: 'Passiva', livello: '$level', costo: 'Gratuito', costoStrutturato: OculumSkillCost(resource: 'nessuna'), descrizione: material.passive, effettiStrutturati: passive));
    }
    final active = oculumParseStructuredEffectsFromText(material.active).effects;
    if (active.isNotEmpty) {
      additions.last.forme.first.effettiStrutturati = active;
      additions.last.forme.first.tipo = active.any((e) => const {'danno','danno_percentuale'}.contains(e.type)) ? 'Attacco' : 'Difesa';
      additions.last.forme.first.descrizione = '${material.effect} Attivazione: ${material.active}. Richiede livello $level.';
    }
  }
  forged.materialAbilities = [...forged.materialAbilities, ...additions];
  forged.peso += addedGrams / 1000;
  final count =
      max(
        readIntValue(target.craftData['blacksmithForgeCount']),
        readIntValue(target.craftData['titleReforgeCount']),
      ) +
      1;
  forged.craftData = {
    ...forged.craftData,
    'blacksmithForgeCount': count,
    'blacksmithReceipts': [...seen, receipt],
    'materialInlays': [
      ...(target.craftData['materialInlays'] as List? ?? []),
      ...details,
    ],
  };
  for (final inlay in details) {
    if (inlay['material'] == 'vitalium_grezzo') {
      oculumEnsureVitaliumInlay(forged, level: readIntValue(inlay['level']));
    }
  }
  forged.note +=
      '\n${preview.kind}: +${preview.damage} Danni, +${preview.defense} Difesa, +${preview.shield} Scudo. Materiali: ${details.map((d) => '${d['material']} ${d['grams']} g').join(', ')}. Vecchi poteri conservati e potenziati; nuovi poteri al livello richiesto.';
  // Commit only after the complete result has been constructed successfully.
  if (vitalium != null) {
    final grams = gramsFor(vitalium);
    final lots = _craftVitaliumPlan(
      inventory,
      grams,
      preferred: vitalium,
      canUseVitalium: canUseVitalium,
    );
    oculumSpendRawVitaliumGrams(
      inventory,
      [for (final lot in lots) lot.item],
      grams,
    );
  }
  final index = inventory.indexOf(target);
  if (target.quantita > 1) {
    target.quantita--;
    target.craftData = {
      ...target.craftData,
      'blacksmithReceipts': [...seen, receipt],
    };
    forged.equipaggiata = false;
    inventory.insert(index + 1, forged);
  } else {
    inventory[index] = forged;
  }
  for (final entry in details) {
    if (entry['material'] == 'vitalium_grezzo') continue;
    var remaining = readIntValue(entry['grams']);
    for (final item in inventory.toList().reversed) {
      if (identical(item, forged) ||
          identical(item, target) ||
          _isVitaliumMaterial(item) ||
          !item.peso.isFinite ||
          oculumNormalizeText(item.nome) !=
              oculumNormalizeText('${entry['inventoryName']}') ||
          remaining == 0) {
        continue;
      }
      final available = max(
        0,
        (item.peso * 1000 * max(0, item.quantita)).round(),
      );
      final taken = min(remaining, available);
      remaining -= taken;
      if (taken == available) {
        inventory.remove(item);
      } else {
        item.quantita = 1;
        item.peso = (available - taken) / 1000;
      }
    }
  }
  return forged;
}

extension _OculumBlacksmith on _OculumHomePageState {
  bool _blacksmithServiceAvailable(BuildContext? merchantDialog) =>
      merchantShopType == 'fabbro' &&
      (merchantIsOpen ||
          merchantDialog != null &&
              merchantDialog.mounted &&
              ModalRoute.of(merchantDialog)?.isActive == true);

  Future<void> showBlacksmithRepair({BuildContext? merchantDialog}) async {
    if (!_blacksmithServiceAvailable(merchantDialog)) return;
    final origin = currentSheetScrollId();
    final candidates = inventario.where(_oculumBlacksmithCanRepair).toList();
    final available = leggiNumero(obserController);
    final item = await showDialog<InventoryItem>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('Fabbro · Ripara'),
        children: [
          if (candidates.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: Text('Nessun equipaggiamento da riparare.'),
            ),
          for (final item in candidates)
            SimpleDialogOption(
              onPressed: available >= oculumBlacksmithRepairCost(item)
                  ? () => Navigator.pop(dialog, item)
                  : null,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                enabled: available >= oculumBlacksmithRepairCost(item),
                title: Text(item.nome),
                subtitle: Text(
                  '${oculumEquipmentUses(item)} / ${oculumEquipmentCapacity(item)} usi',
                ),
                trailing: Text('${oculumBlacksmithRepairCost(item)} Obser'),
              ),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Annulla'),
          ),
        ],
      ),
    );
    if (!mounted ||
        item == null ||
        merchantShopType != 'fabbro' ||
        origin != currentSheetScrollId() ||
        !inventario.contains(item) ||
        !_oculumBlacksmithCanRepair(item)) {
      return;
    }
    if (!merchantIsOpen &&
        (merchantDialog == null ||
            !merchantDialog.mounted ||
            ModalRoute.of(merchantDialog)?.isActive != true)) {
      return;
    }
    final cost = oculumBlacksmithRepairCost(item);
    final balance = leggiNumero(obserController);
    if (balance < cost || !oculumRepairEquipmentWear(item)) return;
    oculumRearmPosteaArmor(item);
    updateOculumHomeUi(() {
      obserController.text = '${balance - cost}';
      invalidateDerivedDataCaches();
    });
    aggiungiLog('[FABBRO] ${item.nome} riparato · −$cost Obser');
    programmaSalvataggio();
  }

  Future<void> showBlacksmithTitleConversion({
    BuildContext? merchantDialog,
  }) async {
    if (!_blacksmithServiceAvailable(merchantDialog)) return;
    final origin = currentSheetScrollId();
    final candidates = inventario
        .where(
          (item) =>
              item.quantita > 0 &&
              item.craftData['titleItem'] != true &&
              oculumEquipmentCanBecomeTitle(item),
        )
        .toList();
    final available = leggiNumero(ascensionDustController);
    final item = await showDialog<InventoryItem>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: Text(t('Fabbro · Titoli Item', 'Blacksmith · Item Titles')),
        children: [
          if (candidates.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: Text(
                t(
                  'Nessun equipaggiamento convertibile.',
                  'No equipment can be converted.',
                ),
              ),
            ),
          for (final candidate in candidates)
            SimpleDialogOption(
              onPressed: available >=
                      oculumItemTitleDustCost(candidate.livelloOggetto)
                  ? () => Navigator.pop(dialog, candidate)
                  : null,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                enabled: available >=
                    oculumItemTitleDustCost(candidate.livelloOggetto),
                title: Text(candidate.nome),
                trailing: Text(
                  '${oculumItemTitleDustCost(candidate.livelloOggetto)} Dust',
                ),
              ),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialog),
            child: Text(t('Annulla', 'Cancel')),
          ),
        ],
      ),
    );
    if (!mounted ||
        item == null ||
        origin != currentSheetScrollId() ||
        merchantShopType != 'fabbro') {
      return;
    }
    if (!merchantIsOpen &&
        (merchantDialog == null ||
            !merchantDialog.mounted ||
            ModalRoute.of(merchantDialog)?.isActive != true)) {
      return;
    }
    convertInventoryItemToTitle(item);
  }

  Widget _blacksmithVitaliumPreview(
    InventoryItem target,
    Iterable<InventoryItem> chosen, {
    required int grams,
    required int embedded,
    required int remaining,
  }) {
    final total = embedded + grams;
    final divisor = total >= 3000 ? 2 : 3;
    final weight = chosen.fold<int>(
      (target.peso * 1000).round(),
      (sum, lot) =>
          sum +
          (_rawVitaliumLot(lot)
              ? grams
              : oculumBlacksmithMinimumGrams(target, lot)),
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF112B27),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: const Color(0xFF467362)),
      ),
      child: Text(
        t(
          'Vitalium · ${formatoPesoMateriali(embedded)} + ${formatoPesoMateriali(grams)} → ${formatoPesoMateriali(total)}\n'
              'Peso finale · ${formatoPesoMateriali(weight)}\n'
              'Scorta residua · ${formatoPesoMateriali(remaining)}\n'
              'Cura · Oculum massimo/$divisor Vita al primo uso riuscito dopo l’attivazione, una sola volta anche con più bersagli.',
          'Vitalium · ${formatoPesoMateriali(embedded)} + ${formatoPesoMateriali(grams)} → ${formatoPesoMateriali(total)}\n'
              'Final weight · ${formatoPesoMateriali(weight)}\n'
              'Remaining stock · ${formatoPesoMateriali(remaining)}\n'
              'Heal · Maximum Oculum/$divisor HP on the first successful use after activation, once even with multiple targets.',
        ),
        key: const ValueKey('fabbro-vitalium-preview'),
        style: const TextStyle(color: Color(0xFFC9F4DC), height: 1.28),
      ),
    );
  }

  Future<void> showBlacksmithCombine() async {
    if (!merchantIsOpen || merchantShopType != 'fabbro') return;
    InventoryItem? target;
    final chosen = <InventoryItem>{};
    final origin = currentSheetScrollId();
    final transition = _campaignTransitionToken;
    final scope = permissionScope;
    String? entry;
    var revision = 0;
    var stockChanged = false;
    final receipt = 'blacksmith:${DateTime.now().microsecondsSinceEpoch}';
    await showDialog<void>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (dialog, update) {
          final totals = <String, int>{};
          int available(InventoryItem item) => totals.putIfAbsent(
            oculumNormalizeText(item.nome),
            () => oculumBlacksmithAvailableGrams(
              inventario,
              target!,
              item.nome,
              canUseVitalium: canEquipInventoryItem,
            ),
          );
          final unique = <String, InventoryItem>{
            if (target != null)
              for (final item in inventario)
                if (!identical(item, target) &&
                    _blacksmithMaterialUsable(item, canEquipInventoryItem) &&
                    available(item) >=
                        oculumBlacksmithMinimumGrams(target!, item))
                  oculumNormalizeText(item.nome): item,
          }.values.toList();
          chosen.retainAll(unique);
          final vitalium = chosen.where(_rawVitaliumLot).firstOrNull;
          final minimum = vitalium == null
              ? 0
              : oculumBlacksmithMinimumGrams(target!, vitalium);
          final grams = entry == null
              ? minimum
              : int.tryParse(entry!.trim(), radix: 10) ?? 0;
          final valid =
              vitalium == null ||
              grams >= minimum && grams <= available(vitalium);
          final embedded = vitalium == null
              ? 0
              : oculumVitaliumInlayGrams(target!);
          List<_VitaliumCraftLot> plan() => _craftVitaliumPlan(
            inventario,
            grams,
            preferred: vitalium,
            canUseVitalium: canEquipInventoryItem,
          );
          final lots = vitalium != null && valid
              ? plan()
              : const <_VitaliumCraftLot>[];
          void preset(int value) => update(() {
            entry = '$value';
            revision++;
            stockChanged = false;
          });
          final preview = target == null
              ? null
              : oculumBlacksmithPreview(target!, chosen);
          final cost = target == null ? 0 : oculumBlacksmithDustCost(target!);
          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 16,
            ),
            title: const Text('Fabbro · Combina'),
            content: SizedBox(
              width: 650,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButtonFormField<InventoryItem>(
                      isExpanded: true,
                      initialValue: target,
                      hint: const Text('Scegli arma, armatura o scudo'),
                      items: [
                        for (final item in inventario.where(
                          (i) =>
                              i.quantita > 0 &&
                              i.peso.isFinite &&
                              i.peso > 0 &&
                              oculumEquipmentCanBecomeTitle(i),
                        ))
                          DropdownMenuItem(
                            value: item,
                            child: Text(
                              item.nome,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => update(() {
                        target = v;
                        chosen.clear();
                        entry = null;
                        stockChanged = false;
                      }),
                    ),
                    if (target != null) ...[
                      Text(
                        '${preview!.kind}\nCosto di questo oggetto: $cost Ascension Dust · precedenti lavorazioni ${max(readIntValue(target!.craftData['blacksmithForgeCount']), readIntValue(target!.craftData['titleReforgeCount']))}.\nLivello ${target!.livelloOggetto} → ${preview.level}; +${preview.damage} Danni, +${preview.defense} Difesa, +${preview.shield} Scudo. Potenziamento vecchi effetti ${preview.percent}%. Peso dei materiali aggiunto all’equipaggiamento.',
                      ),
                      for (final material in unique)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: chosen.contains(material),
                          title: Text(material.nome),
                          subtitle: Text(
                            'Minimo ${oculumBlacksmithMinimumGrams(target!, material)} g · disponibili ${available(material)} g · livello ${oculumBlacksmithMaterialLevel(material)} · forza ${oculumBlacksmithMaterialStrength(material)}'
                            '${identical(vitalium, material) ? '' : '\n${oculumBlacksmithMaterial(material)!.effect}'}',
                          ),
                          onChanged: (v) => update(() {
                            if (_rawVitaliumLot(material)) {
                              entry = null;
                              stockChanged = false;
                            }
                            v == true
                                ? chosen.add(material)
                                : chosen.remove(material);
                          }),
                        ),
                      if (vitalium != null) ...[
                        const SizedBox(height: 8),
                        TextFormField(
                          key: ValueKey('fabbro-vitalium-$revision'),
                          initialValue: entry ?? '$minimum',
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.done,
                          scrollPadding: const EdgeInsets.only(bottom: 64),
                          onChanged: (value) => update(() {
                            entry = value;
                            stockChanged = false;
                          }),
                          decoration: InputDecoration(
                            labelText: t(
                              'Vitalium da inserire',
                              'Vitalium to add',
                            ),
                            suffixText: 'g',
                            border: const OutlineInputBorder(),
                            errorMaxLines: 3,
                            errorText: valid
                                ? null
                                : t(
                                    'Da $minimum a ${available(vitalium)} g interi.',
                                    'Use $minimum to ${available(vitalium)} whole grams.',
                                  ),
                          ),
                        ),
                        Wrap(
                          spacing: 6,
                          children: [
                            TextButton(
                              onPressed: () => preset(minimum),
                              child: Text(t('Minimo', 'Minimum')),
                            ),
                            if (3000 - embedded > minimum &&
                                3000 - embedded <= available(vitalium))
                              OutlinedButton(
                                key: const ValueKey('fabbro-vitalium-soglia'),
                                onPressed: () => preset(3000 - embedded),
                                child: Text(t('Porta a 3 kg', 'Reach 3 kg')),
                              ),
                          ],
                        ),
                        if (valid)
                          _blacksmithVitaliumPreview(
                            target!,
                            chosen,
                            grams: grams,
                            embedded: embedded,
                            remaining: available(vitalium) - grams,
                          ),
                      ],
                      if (stockChanged)
                        Text(
                          t(
                            'Scorta cambiata. Verifica prima di confermare.',
                            'Stock changed. Review before confirming.',
                          ),
                          style: TextStyle(
                            color: Theme.of(dialog).colorScheme.error,
                          ),
                        ),
                      if (unique.isEmpty)
                        const Text(
                          'Nessun materiale raggiunge il minimo d’inserimento. Nessuna risorsa sarà consumata.',
                        ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('Annulla'),
              ),
              FilledButton(
                style: _vitaliumConfirmStyle,
                onPressed:
                    target == null ||
                        chosen.isEmpty ||
                        !valid ||
                        leggiNumero(ascensionDustController) < cost
                    ? null
                    : () {
                        if (!merchantIsOpen ||
                            merchantShopType != 'fabbro' ||
                            currentSheetScrollId() != origin ||
                            !inventario.contains(target) ||
                            permissionScope != scope ||
                            !identical(transition, _campaignTransitionToken) ||
                            leggiNumero(ascensionDustController) <
                                oculumBlacksmithDustCost(target!)) {
                          return;
                        }
                        if (vitalium != null &&
                            (oculumVitaliumInlayGrams(target!) != embedded ||
                                !inventario.contains(vitalium) ||
                                !listEquals(lots, plan()))) {
                          update(() => stockChanged = true);
                          return;
                        }
                        final payable = oculumBlacksmithDustCost(target!);
                        final forged = oculumCombineEquipment(
                          inventario,
                          target!,
                          chosen.toList(),
                          vitaliumGrams: vitalium == null ? null : grams,
                          canUseVitalium: canEquipInventoryItem,
                          receipt: receipt,
                          ownerPower: scoutTotalPowerAt(schedaCorrente),
                        );
                        if (forged == null) return;
                        ascensionDustController.text =
                            '${leggiNumero(ascensionDustController) - payable}';
                        invalidateDerivedDataCaches();
                        aggiungiLog(
                          '[FABBRO] ${forged.nome}: −$payable Dust. ${forged.note.split('\n').last}',
                        );
                        programmaSalvataggio();
                        Navigator.pop(dialog);
                      },
                child: Text('Combina · $cost Dust'),
              ),
            ],
          );
        },
      ),
    );
    if (mounted) {
      // ignore: invalid_use_of_protected_member
      setState(() {});
    }
  }
}
