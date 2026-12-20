import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/resolution.dart' show FightBeat, Strike;
import 'package:oculum/fight/stage.dart' show EivaStage;
import 'package:oculum/main.dart';
import 'oculum_eiva_integration_test.dart' show openEivaForTest;
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_monster_reactions_test.dart' show mountedMonster;
import 'oculum_october27_resources_test.dart' show closeFixture;

InventoryItem _equipment({bool protection = false, int grams = 500}) {
  final item = InventoryItem(
    nome: 'Intreccio',
    peso: 4,
    quantita: 1,
    note: '',
    arma: !protection,
    protegge: protection,
    craftData: {
      'materialInlays': [
        {'material': 'vitalium_grezzo', 'grams': grams},
      ],
    },
  );
  oculumEnsureVitaliumInlay(item);
  return item;
}

Future<void> _pump(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 410));
  await t.pump();
}

Future<void> _tap(WidgetTester t, Finder f) async {
  expect(f, findsOneWidget);
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _pump(t);
}

void main() {
  testWidgets(
    'A material-only craft can be inspected without generating a stock skill',
    (t) async {
      final (s, p) = await mountFight(t);
      try {
        final item = _equipment();
        s.inventario.add(item);
        final dialog = showDialog<void>(
          context: s.context as BuildContext,
          builder: (_) => Dialog(
            child: SingleChildScrollView(child: p.itemTitleEditor(item)),
          ),
        );
        await _pump(t);
        expect(find.text('Aggiungi skill dell’oggetto'), findsOneWidget);
        await _tap(t, find.textContaining('Intarsio · Vitalium Grezzo'));
        await _tap(t, find.text('Forma 1'));
        expect(find.text('Usa skill dell’oggetto'), findsOneWidget);
        expect(item.ability, isNull);
        Navigator.of(t.element(find.byType(Dialog))).pop();
        await _pump(t);
        await dialog;
      } finally {
        await closeFixture(t, p);
      }
    },
  );

  testWidgets(
    'Changing the monster sheet during a prepared weapon hit credits the original actor once',
    (t) async {
      final previous = oculumFightGraphicsEnabled.value;
      oculumFightGraphicsEnabled.value = true;
      addTearDown(() => oculumFightGraphicsEnabled.value = previous);
      final (s, p) = await mountedMonster(t, hp: 70);
      s.activeCampaignId = 'inlay-monster';
      try {
        s.masterInitiativeGroups.first['trainingMode'] = true;
        s.fortuna = 0;
        s.currentHpController.text = '100';
        s.resilienzaController.text = '30';
        p.setResourceCurrent('resilienza', 30);
        s.scudoController.text = '0';
        s.scudoOculumController.text = '0';
        s.scudoCriticoController.text = '0';
        p.saveSheet();
        s.schedaCorrente = 1;
        p.load(s.schedePersonaggio[1] as Map<String, dynamic>);
        s.oculumController.text = '11';
        p.setResourceCurrent('oculum', 11);
        final item = _equipment();
        s.inventario
          ..clear()
          ..add(item);
        p.equipItem(item, true);
        p.invalidateDerivedCaches();
        final use = p.useEquipment(
          item,
          item.materialAbilities.single.forme.single,
        );
        await _pump(t);
        await _tap(t, find.text('Conferma').last);
        await use;
        expect(p.resourceCurrent('volonta'), 7);
        expect(p.visibleResourceCurrent('oculum'), 11);
        expect(p.currentHp(), 70);
        p.saveSheet();
        s.schedaCorrente = 0;
        p.load(s.schedePersonaggio.first as Map<String, dynamic>);
        final player = p.ownerTag();
        final encounter = p.activeCombatEncounterId;
        s.updateOculumHomeUi(() {
          s.paginaCorrente = 0;
          s.activeGameMod = '';
          s.temiOldSchool = false;
          s.nuovoDesignOculum = 'cattedrale';
          s.referenceSheetSection = 'general';
          s.datiCaricati = true;
          s.tutorialCompletato = true;
        });
        await _pump(t);
        await _tap(t, find.byKey(ValueKey('eiva_open_$encounter')).first);
        s.datiCaricati = false;
        expect(find.byType(EivaStage), findsOneWidget);
        p.turn();
        final hit =
            s.onlineCombatRequests.values.single as Map<String, dynamic>;
        expect(hit['activityResource'], 'reazione');
        expect(hit['vitaliumWeaponClaim'], isNotNull);
        // Fix the opposed roll, not the paid cost, target or acknowledgment.
        hit.addAll({'attack': 21, 'natural': 10, 'damage': 28});
        await p.resolveCombatDefense(hit, 'cm', 13, natural: 8);
        expect(hit['status'], 'resolved');
        expect((hit['damageReceipt'] as Map)['hpLost'], greaterThan(0));
        expect(p.ownerTag(), player);
        expect(s.schedePersonaggio.last['currentHp'], '73');
        await p.resolveCombatDefense(hit, 'cm', 13, natural: 8);
        expect(s.schedePersonaggio.last['currentHp'], '73');
        await _pump(t);
        final cues = t
            .widget<EivaStage>(find.byType(EivaStage))
            .events
            .where((m) => m.id.startsWith('vitalium:'));
        expect(cues, hasLength(1));
        expect(cues.single.to, hit['sourceTag']);
        expect(cues.single.healed, 3);
        expect(
          t
              .widget<EivaStage>(find.byType(EivaStage))
              .actors
              .singleWhere((a) => a.id == hit['sourceTag'])
              .hp,
          73,
        );
      } finally {
        await closeFixture(t, p);
      }
    },
  );

  for (final block in ['read-only', 'downed']) {
    testWidgets('No paid preparation when $block arrives during confirmation', (
      t,
    ) async {
      final (s, p) = await mountFight(t);
      try {
        final item = _equipment();
        s.currentHpController.text = '8';
        s.inventario
          ..clear()
          ..add(item);
        p.equipItem(item, true);
        p.invalidateDerivedCaches();
        final form = item.materialAbilities.single.forme.single;
        final will = p.resourceCurrent('volonta');
        final use = p.useEquipment(item, form);
        await _pump(t);
        if (block == 'read-only') {
          s.schedePersonaggio.first['realtimeReadOnlyByMaster'] = true;
        } else {
          s.masterInitiativeTokens.first['status'] = 'downed';
        }
        await _tap(t, find.text('Conferma').last);
        await use;
        expect(p.resourceCurrent('volonta'), will);
        expect(form.cooldownStrutturato!.ready, isTrue);
        expect(item.craftData.containsKey('vitaliumInlayCharge'), isFalse);
      } finally {
        await closeFixture(t, p);
      }
    });
  }

  for (final (guest, grams, heal) in [
    (false, 500, 4),
    (true, 2999, 4),
    (true, 3000, 6),
  ]) {
    testWidgets(
      '${guest ? 'Guest phone' : 'Master training'} uses maximum Oculum (8 left of 12) with a $grams g inlay in Fight',
      (t) async {
        final previous = oculumFightGraphicsEnabled.value;
        oculumFightGraphicsEnabled.value = true;
        addTearDown(() => oculumFightGraphicsEnabled.value = previous);
        final (s, raw, _, _, group, _, _) = await openEivaForTest(
          t,
          guest,
          campaignId: 'test-inlay',
        );
        final p = raw as OculumPerformanceProbe;
        s.datiCaricati = false;
        try {
          if (!guest) group['trainingMode'] = true;
          final item = _equipment(protection: guest, grams: grams);
          s.updateOculumHomeUi(() {
            s.fortuna = 0;
            s.oculumController.text = '12';
            p.setResourceCurrent('oculum', 8);
            s.resilienzaController.text = '20';
            p.setResourceCurrent('resilienza', 20);
            s.currentHpController.text = '8';
            s.inventario
              ..clear()
              ..add(item);
            p.equipItem(item, true);
            p.invalidateDerivedCaches();
          });
          s.notifyActiveSheetSummaryChanged();
          await _pump(t);
          final will = p.resourceCurrent('volonta');
          final hp = p.currentHp();
          await _tap(t, find.byKey(const ValueKey('eiva_actions')));
          await _tap(
            t,
            find.byKey(ValueKey('eiva_role_${guest ? 'defense' : 'attack'}')),
          );
          await _pump(t);
          await _tap(
            t,
            find.textContaining('Intarsio · Vitalium Grezzo').first,
          );
          await _pump(t);
          expect(
            find.byKey(const ValueKey('vitalium-inlay-preview')),
            findsOneWidget,
          );
          expect(
            find.text('Cura personale · +$heal Vita base'),
            findsOneWidget,
          );
          expect(find.textContaining('I dadi degli effetti'), findsNothing);
          await _tap(t, find.text('Conferma').last);
          expect(p.resourceCurrent('volonta'), will - 1);
          expect(
            item
                .materialAbilities
                .single
                .forme
                .single
                .cooldownStrutturato!
                .remaining,
            3,
          );
          expect(p.currentHp(), hp);
          expect(item.ability, isNull);
          final tag = p.ownerTag();
          final request = <String, dynamic>{
            'id': 'inlay-impact',
            'attackGroupId': 'group',
            'scope': p.permissionScope,
            'encounterId': p.activeCombatEncounterId,
            'sourceTag': 'ENEMY',
            'sourceName': 'Arciere',
            'sourceFightInstance': 'active-1',
            'targetFightInstance': 'active-1',
            'targetTag': tag,
            'status': 'pending',
            'attack': 18,
            'damage': 12,
            'natural': 10,
            'choice': 'vc',
            'level': 0,
            'grade': 0,
            'element': 'fisico',
            'difficulty': 'normale',
          };
          s.onlineCombatRequests[request['id']] = request;
          final stage = find.byType(EivaStage);
          Iterable<FightBeat> cues() => t
              .widget<EivaStage>(stage)
              .events
              .where((m) => m.id.startsWith('vitalium:'));
          expect(cues(), isEmpty);
          for (var i = 0; i < 2; i++) {
            await p.resolveCombatDefense(request, 'cm', 23, natural: 11);
            await _pump(t);
            expect(request['status'], 'resolved');
            // A weapon is unused by a parry. The guest's protected item is.
            expect(p.currentHp(), hp + (guest ? heal : 0));
            expect(cues(), hasLength(guest ? 1 : 0));
            if (guest) {
              final cue = cues().single;
              expect(cue.kind, Strike.heal);
              expect(cue.healed, heal);
              expect(p.resourceCurrent('oculum'), 8);
              expect(cue.to, tag);
              expect(
                jsonEncode(p.snapshot()),
                isNot(contains(cue.id.split(':').last)),
              );
            }
          }
          expect(t.takeException(), isNull);
        } finally {
          if (guest) s.realtimeService = null;
          await closeFixture(t, p);
        }
      },
    );
  }
}
