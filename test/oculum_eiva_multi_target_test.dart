import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/resolution.dart';
import 'package:oculum/fight/settings.dart';
import 'package:oculum/fight/stage.dart';
import 'package:oculum/main.dart';
import 'package:oculum/services/oculum_realtime_service.dart';
import 'package:oculum/widgets/oculum_attack_planner.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

const _opponents = ['ENEMY', 'OTHER', 'THIRD'];

Future<void> _prepareAnymareap(
  WidgetTester tester,
  dynamic state,
  OculumPerformanceProbe probe,
) async {
  state.schedePersonaggio[0]['monsterBookSourceId'] = oculumSoulFighterEliteId;
  state.tipoSchedaController.text = 'Mostro';
  state.titoli.clear();
  state.arti.clear();
  state.skills.clear();
  state.inventario.clear();
  state.buffMalusRapidiController.clear();
  state.activeStructuredEffects.clear();
  state.masterInitiativeTokens.addAll([
    <String, dynamic>{
      'id': _opponents.last,
      'sheetTag': _opponents.last,
      'name': 'Terzo nemico',
      'side': 'enemy',
      'status': 'ready',
    },
    <String, dynamic>{
      'id': 'ALLY',
      'sheetTag': 'ALLY',
      'name': 'Alleato',
      'side': 'party',
      'status': 'ready',
    },
  ]);
  state.masterInitiativeActiveIndex = 0;
  state.masterInitiativeTokens.first['actionUsed'] = false;
  probe.recordCurrentEncounter();
  state.attaccoRapidoController.text = '30';
  probe.invalidateDerivedCaches();

  final art = oculumAnymareapArt()..integritaCorrente = 30;
  state.oculumController.text = '8';
  state.currentOculumController.text = '8';
  state.arti.add(art);
  probe.invalidateDerivedCaches();
  final before = probe.availableArtResource('oculum');
  final activation = probe.useArtSkill(0, 0, 1, again: true);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(find.text('Attiva e spendi'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await activation;
  expect(probe.availableArtResource('oculum'), before - 4);
  expect(art.skills.first.cooldownPerLivello.first.remaining, 4);
}

class _Transport extends OculumRealtimeService {
  _Transport()
    : super(
        roomId: 'fake',
        playerName: 'Guest',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = 'player';
  }
  @override
  bool get isConnected => true;
  final sent = <(String, Map<String, dynamic>)>[];
  @override
  Future<bool> sendCombatEvent(
    String event,
    Map<String, dynamic> payload,
  ) async {
    sent.add((event, Map<String, dynamic>.from(payload)));
    return true;
  }
}

void main() {
  testWidgets(
    'Open Missile requires each opponent exactly once, ordinary attacks can repeat',
    (tester) async {
      final (state, p) = await mountFight(tester);
      final sheet = state.schedePersonaggio.first as Map<String, dynamic>;
      Future<void> open() async {
        final planned = p.planAttack(total: 30, natural: 10, maximum: 2);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        final dialog = find.byType(OculumAttackPlanner);
        final plan = tester.widget<OculumAttackPlanner>(dialog);
        final missile = sheet['monsterBookSourceId'] == 'meccanio';
        expect(plan.distinctTargets, missile);
        expect(
          find.byTooltip('Ripeti sul bersaglio'),
          missile ? findsNothing : findsOneWidget,
        );
        if (missile) {
          expect(plan.targets.keys, unorderedEquals(['ENEMY', 'OTHER']));
          expect(plan.minimumTargets, 2);
          expect(
            tester
                .widget<FilledButton>(
                  find.widgetWithText(FilledButton, 'Dichiara e tira'),
                )
                .onPressed,
            isNull,
          );
        }
        // A stale or redirected plan must be checked again after dismissal.
        Navigator.of(tester.element(dialog)).pop(
          missile
              ? const OculumAttackPlan(
                  'ENEMY',
                  'vc',
                  '',
                  additionalTargetIds: ['ENEMY'],
                )
              : null,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await planned;
      }

      await open();
      sheet['monsterBookSourceId'] = 'meccanio';
      state.tipoSchedaController.text = 'Mostro';
      p.invalidateDerivedCaches();
      p.applyEffects(
        meccanioTechnique('missile').forme.first.effettiStrutturati,
      );
      final before = p.combatTurnResources();
      await open();
      expect(p.combatTurnResources(), before);
      expect(
        (state.onlineCombatRequests as Map).values.whereType<Map>().where(
          (req) => req['attackGroupId'] != null,
        ),
        isEmpty,
      );
      await closeFixture(tester, p);
    },
  );
  for (final guest in [false, true]) {
    testWidgets(
      'Eiva declares one Anymareap against three enemies (guest $guest)',
      (tester) async {
        final (state, p) = await mountFight(tester);
        await _prepareAnymareap(tester, state, p);
        final music = fightSettings.music;
        final fx = fightSettings.fx;
        addTearDown(() {
          fightSettings.music = music;
          fightSettings.fx = fx;
        });
        final owner = p.ownerTag();
        final encounterId = state.selectedMasterInitiativeGroupId as String;
        final group =
            state.masterInitiativeGroups.first as Map<String, dynamic>;
        final roster =
            state.masterInitiativeTokens as List<Map<String, dynamic>>;
        for (final t in roster) {
          t['fightInstanceId'] = 'active-1';
        }
        group['fightInstanceId'] = 'active-1';
        group['fightStarted'] = true;
        group['tokens'] = roster;
        final shared = <String, dynamic>{
          ...group,
          'encounterId': encounterId,
          'tokens': [
            for (final t in roster) {...t},
          ],
        };
        final tx = _Transport();
        if (guest) {
          state.modalitaMaster = false;
          state.realtimeService = tx;
          state.realtimeVisibleInitiativeSnapshot = shared;
          state.realtimeSelectedEncounterId = encounterId;
        }
        state.updateOculumHomeUi(() {
          state.paginaCorrente = 0;
          state.activeGameMod = '';
          state.temiOldSchool = false;
          state.nuovoDesignOculum = 'cattedrale';
          state.referenceSheetSection = 'general';
          state.datiCaricati = true;
        });
        fightSettings.music = 0;
        fightSettings.fx = 0;
        await tester.pump();
        Future<void> tap(Finder f) async {
          await tester.ensureVisible(f.first);
          await tester.tap(f.first);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 415));
          await tester.pump();
        }

        await tap(find.byKey(ValueKey('eiva_open_$encounterId')));
        expect(find.byType(EivaStage), findsOneWidget);
        if (guest) {
          tester.view.physicalSize = const Size(390, 844);
          await tester.pump();
        }
        EivaStage scene() => tester.widget<EivaStage>(find.byType(EivaStage));
        expect(p.combatTurnResources()['actions'], 1);
        if (guest) {
          await tap(find.byKey(const ValueKey('eiva_participants')));
          await tap(find.byKey(const ValueKey('eiva_participant_ENEMY')));
          await tap(find.text('Attacca'));
        } else {
          await tap(find.byKey(const ValueKey('eiva_actions')));
          await tap(find.text('Attacca un bersaglio'));
        }
        final plan = tester.widget<OculumAttackPlanner>(
          find.byType(OculumAttackPlanner),
        );
        expect(plan.targets.keys, unorderedEquals(_opponents));
        expect(plan.maximumTargets, 3);
        expect(plan.distinctTargets, isTrue);
        expect(find.byTooltip('Ripeti sul bersaglio'), findsNothing);
        expect(find.byTooltip('Rimuovi colpo ripetuto'), findsNothing);
        for (final tag in ['OTHER', 'THIRD']) {
          final tile = find.widgetWithText(
            CheckboxListTile,
            plan.targets[tag]!,
          );
          await tap(tile);
          expect(tester.widget<CheckboxListTile>(tile).value, isTrue);
        }
        await tap(find.text('Dichiara e tira'));
        for (int i = 0; i < 15; i++) {
          await tester.runAsync(() async {
            await Future<void>.delayed(const Duration(milliseconds: 30));
          });
          await tester.pump(const Duration(milliseconds: 200));
          if ((state.onlineCombatRequests as Map).length >= 3) break;
        }
        final packets = (state.onlineCombatRequests as Map).values
            .whereType<Map>()
            .where((request) => request['attackGroupId'] != null)
            .toList();
        expect(packets, hasLength(3));
        expect(packets.map((m) => m['targetTag']), unorderedEquals(_opponents));
        expect(packets.map((m) => m['sourceTag']).toSet(), {owner});
        expect(packets.map((m) => m['attackGroupId']).toSet(), hasLength(1));
        expect(packets.map((m) => m['id']).toSet(), hasLength(3));
        expect(packets.map((m) => m['natural']).toSet(), hasLength(1));
        expect(packets.map((m) => m['element']).toSet(), {'spirituale'});
        expect(p.combatTurnResources()['actions'], 0);
        expect(scene().events.map((m) => m.to), unorderedEquals(_opponents));
        final attackId = packets.first['attackGroupId'] as String;
        expect(attackId, isNotEmpty);
        expect(scene().events.map((m) => m.groupId), everyElement(attackId));
        expect(scene().events.every((e) => e.pending), isTrue);
        if (guest) {
          final sent = tx.sent
              .where((e) => e.$1 == 'combat_attack')
              .map((e) => e.$2);
          expect(
            sent.map((m) => m['id']),
            unorderedEquals(packets.map((m) => m['id'])),
          );
        }
        final spends = packets
            .expand(
              (req) => (req['turnResourceSpends'] as List? ?? const [])
                  .whereType<Map>(),
            )
            .map((spend) => spend['activityResource'])
            .toList();
        expect(spends, ['azione']);
        if (guest) {
          state.realtimeUsers = <Map<String, dynamic>>[
            for (final target in _opponents)
              {
                'sessionId': 'session-$target',
                'activeSheetTag': target,
                'localSheetTags': [target],
                'role': 'player',
              },
          ];
          // Three independent defenses arrive out of order. Replayed results
          // must not replace the first accepted receipt or consume another action.
          for (final req in packets.reversed) {
            final target = req['targetTag'];
            final avoided = target == 'THIRD';
            final shield = target == 'OTHER';
            final reply = <String, dynamic>{
              ...req.cast<String, dynamic>(),
              'scope': p.permissionScope,
              'campaignId': p.permissionCampaignId,
              'status': 'resolved',
              'senderTag': target,
              'senderRole': 'player',
              'sessionId': 'session-$target',
              'defense': (req['attack'] as int) + (avoided ? 31 : -21),
              'defenseChoice': avoided ? 'riflessi' : 'cm',
              'defenseNatural': avoided ? 18 : 2,
              'outcome': avoided ? 'avoided' : 'full',
              'damageReceipt': {
                'hpLost': avoided || shield ? 0 : 7,
                'shieldLost': shield ? 5 : 0,
              },
              'damageDisplayImpact': {
                'hpLost': avoided || shield ? 0 : 7,
                'shieldLost': shield ? 5 : 0,
                'shieldBroken': shield,
              },
            }..remove('turnResourceSpends');
            p.receiveCombat('combat_defense', reply);
            p.receiveCombat('combat_defense', {
              ...reply,
              'damageReceipt': {'hpLost': 222},
            });
            await tester.pump();
          }
          await tester.pump();
          expect(scene().events.where((m) => m.pending), isEmpty);
          expect(scene().events, hasLength(3));
          expect(scene().events.map((m) => m.groupId), everyElement(attackId));
          expect(
            scene().events.singleWhere((b) => b.to == 'THIRD').contact,
            Contact.dodge,
          );
          final absorbed = scene().events.singleWhere((b) => b.to == 'OTHER');
          expect(absorbed.contact, Contact.absorbed);
          expect(absorbed.hp, 0);
          expect(absorbed.wards.single, (
            amount: 5,
            broken: true,
            purple: false,
          ));
          expect(scene().events.singleWhere((b) => b.to == 'ENEMY').hp, 7);
          expect(p.combatTurnResources()['actions'], 0);
        }
        expect(tester.takeException(), isNull);
        state.realtimeService = null;
        await closeFixture(tester, p);
      },
    );
  }
}
