import 'dart:convert';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

void main() {
  _testHistoryAndProgression();
  test(
    'All 13 grades have 36 distinct items in each setting with usable forms',
    () {
      final names = <String>{};
      final techniques = <String>{};
      for (final level in [
        0,
        10,
        30,
        40,
        50,
        60,
        70,
        80,
        90,
        100,
        120,
        150,
        200,
      ]) {
        for (final postea in [false, true]) {
          final kits = oculumRiteEquipmentCatalog(level, postea: postea);
          expect(kits.map((k) => k.id).toSet(), hasLength(12));
          final items = kits.expand((k) => k.items).toList();
          expect(items, hasLength(36));
          for (final item in items) {
            expect(names.add(item.nome), isTrue, reason: item.nome);
            expect(item.livelloOggetto, level);
            expect(item.gradoOggetto, oculumGradeForLevel(level));
            expect(item.gradoRichiesto, item.gradoOggetto);
            expect(oculumEquipmentUses(item), oculumEquipmentCapacity(item));
            if (item.arma) {
              expect(
                oculumNormalizeElementId(item.elementoDanno) == 'plasma',
                postea,
              );
            }
            if (item.protegge) {
              expect(oculumWearProtectionKind(item), isNotNull);
            }
            final clone = InventoryItem.fromJson(
              jsonDecode(jsonEncode(item.toJson())),
            );
            final skill = clone.ability!;
            techniques.add(skill.nome);
            expect(skill.forme, hasLength(3));
            for (final (i, form) in skill.forme.indexed) {
              expect(form.costoStrutturato!.isValid(), true);
              expect(form.costoStrutturato!.amountExpression, '${i + 1}');
              expect(form.cooldownStrutturato!.ready, true);
              expect(form.cooldownStrutturato!.amount, greaterThanOrEqualTo(3));
              expect(int.parse(form.livello), inInclusiveRange(level, 200));
              expect(form.effettiStrutturati, isNotEmpty);
              for (final effect in form.effettiStrutturati) {
                expect(
                  oculumEvaluateStructuredEffectValue(
                    effect,
                    variables: {'livello': level, 'grado': item.gradoOggetto},
                  ),
                  greaterThan(0),
                );
              }
            }
          }
        }
      }
      expect(names, hasLength(936));
      expect(techniques, hasLength(72));
    },
  );

  test(
    'An origin die and a level grant are paid once even after selling a kit',
    () {
      for (final (id, minAmount, maxAmount) in [
        ('povero_citta', 1, 4),
        ('benestante', 21, 70),
        ('contatto_naturale', 0, 0),
      ]) {
        final state = <String, dynamic>{};
        final items = <InventoryItem>[];
        final outfit = oculumRiteOutfit(30, backgroundId: id);
        final grant = oculumGrantRiteEquipment(
          planarState: state,
          inventory: items,
          newCharacter: true,
          outfit: outfit,
          random: Random(1),
        );
        expect(grant.levelObser, 41);
        expect(grant.backgroundObser, inInclusiveRange(minAmount, maxAmount));
        expect(grant.obser, grant.backgroundObser + 41);
        expect(items, hasLength(3));
        items.clear();
        final restored = jsonDecode(jsonEncode(state)) as Map<String, dynamic>;
        final retry = oculumGrantRiteEquipment(
          planarState: restored,
          inventory: items,
          newCharacter: true,
          outfit: oculumRiteOutfit(200, backgroundId: 'benestante'),
        );
        expect(retry.obser, 0);
        expect(items, isEmpty);
        final legacy = <String, dynamic>{};
        expect(
          oculumGrantRiteEquipment(
            planarState: legacy,
            inventory: items,
            newCharacter: false,
            outfit: outfit,
          ).granted,
          isFalse,
        );
        expect(legacy, isEmpty);
        expect(items, isEmpty);
        legacy['creationStartingObser'] = {'amount': 22};
        expect(
          oculumGrantRiteEquipment(
            planarState: legacy,
            inventory: items,
            newCharacter: true,
            outfit: outfit,
          ).obser,
          41,
        );
        expect(legacy['creationStartingObser']['amount'], 22);
      }
    },
  );
}

InventoryItem _forgeRiteItem(InventoryItem piece, String receipt) {
  final material = InventoryItem(
    nome: 'Vitalium Grezzo',
    peso: .5,
    quantita: 1,
    note: '',
    craftData: {
      'material': 'vitalium_grezzo',
      'inlayMinimumGrams': 500,
      'materialLevel': 0,
    },
  );
  final inventory = [piece, material];
  final result = oculumCombineEquipment(
    inventory,
    piece,
    [material],
    receipt: receipt,
    ownerPower: 100,
  )!;
  expect(inventory, [result]);
  return result;
}

void _testHistoryAndProgression() {
  test(
    'All careers suggest distinct families in their own setting, with an explicit weapon taking priority',
    () {
      int paths = 0;
      for (final origin in oculumStarterBackgrounds) {
        if (origin.conMaster) continue;
        final choices = <String>{};
        for (final path in origin.percorsi) {
          final outfit = oculumRiteOutfit(
            120,
            backgroundId: origin.id,
            backgroundPath: path,
          );
          expect(
            outfit.kit.postea,
            origin.luogo == 'Postea',
            reason: origin.id,
          );
          expect(outfit.items, hasLength(3));
          expect(
            choices.add(outfit.kit.id),
            true,
            reason: '${origin.id} $path',
          );
          expect(
            oculumRiteOutfit(
              0,
              backgroundId: origin.id,
              backgroundPath: path,
              weapons: ['ascia'],
            ).kit.weapon,
            'Ascia',
          );
          ++paths;
        }
      }
      expect(paths, 87);
      final stale = oculumRiteOutfit(
        1,
        kitId: 'rite_regni_lancia',
        backgroundId: 'artigiano_di_postea',
        backgroundPath: 'Tecnico di innesti',
      );
      expect(stale.kit.id, 'rite_postea_bastone');
      expect(
        oculumRiteOutfit(
          1,
          origin: 'Officina di Postea',
          specialty: 'Arciere',
        ).kit.id,
        'rite_postea_arco',
      );
      expect(
        oculumRiteOutfit(1, origin: 'Prateria', specialty: 'Arciere').kit.id,
        'rite_regni_arco',
      );
    },
  );
  test(
    'One, two and full sets follow actual level, keep distinct weapons and exclude hidden extras',
    () {
      for (final (level, expected) in [
        (-1, 1),
        (0, 1),
        (1, 1),
        (2, 2),
        (9, 2),
        (10, 3),
        (200, 3),
        (222, 3),
      ]) {
        final outfit = oculumRiteOutfit(
          level,
          firstPiece: 'coat',
          specialty: 'guardia',
        );
        expect(outfit.items, hasLength(expected));
        expect(outfit.items.first.craftData['clothing'], true);
        expect(outfit.items.first.livelloOggetto, max(0, level));
        expect(
          outfit.items.first.ability!.forme.last.livello,
          '${max(level, min(200, max(level, 0) + 8))}',
        );
        final dual = oculumRiteOutfit(
          level,
          weapons: ['Ascia', 'ascia', 'invalida', 'Pugnale', 'Spada'],
        );
        expect(
          dual.items
              .where((e) => e.arma)
              .map((e) => e.craftData['creationStarterWeapon']),
          level < 2 ? ['Ascia'] : ['Ascia', 'Pugnale'],
        );
        expect(dual.items.length, expected + (level >= 10 ? 1 : 0));
        expect(dual.items.where((e) => e.protegge).length, level >= 10 ? 2 : 0);
        expect(
          dual.items.every((i) => i.equipaggiata && i.quantita == 1),
          true,
        );
      }
    },
  );
  test(
    'The story changes the signature piece and eventual effect, with no personal text in shared gear',
    () {
      const marker = 'PRIVATE_SYNTHETIC_9104';
      final a = oculumRiteOutfit(1, story: '$marker, guaritrice del porto');
      final b = oculumRiteOutfit(1, story: '$marker, fuggitiva dei vicoli');
      expect(a.aptitude, 'Medicina');
      expect(a.items.single.craftData['clothing'], true);
      expect(b.aptitude, 'Velo');
      expect(b.items.single.arma, true);
      final state = <String, dynamic>{};
      final grant = oculumGrantRiteEquipment(
        planarState: state,
        inventory: [],
        newCharacter: true,
        outfit: a,
      );
      final item = grant.items.single;
      expect(
        item.ability!.forme.last.effettiStrutturati.map((e) => e.target),
        contains('Medicina'),
      );
      expect(jsonEncode(item.toJson()), isNot(contains(marker)));
      expect(jsonEncode(state), isNot(contains(marker)));
      final other = <String, dynamic>{};
      oculumGrantRiteEquipment(
        planarState: other,
        inventory: [],
        newCharacter: true,
        outfit: a,
      );
      expect(
        oculumRiteEquipmentBlock(other, item, item.ability!.forme.first),
        contains('origine'),
      );
      expect(
        oculumRiteEquipmentBlock(state, item, item.ability!.forme.first),
        isNull,
      );
      final preview = a.items.single;
      expect(
        oculumRiteEquipmentBlock(state, preview, preview.ability!.forme.first),
        isNotNull,
      );
    },
  );
  test(
    'Practice and paid forge receipts unlock forms II and III. Exactly 75 percent passes. Repair restores it.',
    () {
      for (final level in [1, 200]) {
        final state = <String, dynamic>{};
        final outfit = oculumRiteOutfit(
          level,
          firstPiece: 'weapon',
          kitId: 'rite_regni_spada',
        );
        final grant = oculumGrantRiteEquipment(
          planarState: state,
          inventory: [],
          newCharacter: true,
          outfit: outfit,
        );
        var item = grant.items.first;
        final id = item.craftData['riteEquipment']['id'];
        final progress = state['creationRiteEquipment']['pieces'][id] as Map;
        String? block(int form) => oculumRiteEquipmentBlock(
          state,
          item,
          item.ability!.forme[form - 1],
        );
        progress['uses'] = 4;
        expect(block(2), contains('4/5'));
        progress['uses'] = 5;
        expect(block(2), isNull);
        final form = item.ability!.forme[1];
        bool available(int l) => oculumEquipmentSkillLevelAvailable(
          characterLevel: l,
          itemLevel: oculumEquipmentSkillItemLevel(item, form),
          formLevel: form.livello,
        );
        expect(available(level), level == 200);
        expect(available(min(200, level + 3)), true);
        progress['uses'] = 14;
        expect(block(3), contains('14/15'));
        progress['uses'] = 15;
        expect(block(3), contains('0/2'));
        item = _forgeRiteItem(item, 'sintetica-a');
        expect(block(3), contains('1/2'));
        final bad = InventoryItem.fromJson(
          jsonDecode(jsonEncode(item.toJson())),
        );
        bad.craftData['blacksmithForgeCount'] = 2;
        bad.craftData['blacksmithReceipts'] = ['sintetica-a', 'sintetica-a'];
        expect(oculumRiteForgeCount(bad), 1);
        item = _forgeRiteItem(item, 'sintetica-b');
        final saved = InventoryItem.fromJson(
          jsonDecode(jsonEncode(item.toJson())),
        );
        item = saved;
        expect(
          oculumEquipmentSkillItemLevel(item, item.ability!.forme[2]),
          level,
        );
        expect(oculumRiteForgeCount(item), 2);
        expect(block(3), isNull);
        final quarter = oculumEquipmentCapacity(item) ~/ 4;
        oculumSpendEquipmentWear(item, quarter);
        expect(block(3), isNull);
        oculumSpendEquipmentWear(item, 1);
        expect(block(3), contains('75%'));
        expect(block(2), isNull);
        expect(oculumRepairEquipmentWear(item), true);
        expect(block(3), isNull);
        item.ability!.forme[0].cooldownStrutturato!.activate();
        expect(block(2), contains('Recupero'));
        expect(block(3), contains('Recupero'));
      }
    },
  );
}
