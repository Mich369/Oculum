import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/stage.dart';
import 'package:oculum/fight/settings.dart';
import 'package:oculum/fight/resolution.dart';
import 'package:oculum/main.dart'
    show oculumFightGraphicsEnabled, oculumGraphicsEnabled;
import 'package:oculum/services/oculum_realtime_service.dart';
import 'package:oculum/services/oculum_auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

class _Transport extends OculumRealtimeService {
  _Transport()
    : super(
        roomId: 'eiva-sim',
        playerName: 'Guest',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = 'player';
  }
  @override
  bool get isConnected => true;
  final turnPackets = <Map<String, dynamic>>[];
  @override
  Future<bool> sendCombatEvent(
    String event,
    Map<String, dynamic> payload,
  ) async {
    if (event == 'combat_help' && payload['helpMode'] == 'eiva_turn_v1') {
      turnPackets.add(Map<String, dynamic>.from(payload));
      return true;
    }
    return false;
  }
}

Future<
  (
    dynamic,
    dynamic,
    String,
    String,
    Map<String, dynamic>,
    List<Map<String, dynamic>>,
    Map<String, dynamic>,
  )
>
openEivaForTest(WidgetTester tester, bool guest, {String? campaignId}) async {
  final (state, p) = await mountFight(tester);
  if (campaignId != null) state.activeCampaignId = campaignId;
  final owner = p.ownerTag();
  final encounterId = state.selectedMasterInitiativeGroupId as String;
  final group = state.masterInitiativeGroups.first as Map<String, dynamic>;
  final roster = state.masterInitiativeTokens as List<Map<String, dynamic>>;
  roster.first['fightTeamId'] = 'team:blue';
  roster.last
    ..['name'] = 'Guaritrice'
    ..['side'] = 'party';
  roster.add(<String, dynamic>{
    'id': 'PARTNER',
    'sheetTag': 'PARTNER',
    'name': 'Compagno',
    'status': 'ready',
    'side': 'party',
  });
  for (final token in roster) {
    token['fightInstanceId'] = 'active-1';
  }
  group['fightInstanceId'] = 'active-1';
  group['fightStarted'] = false;
  group['tokens'] = roster;
  final shared = <String, dynamic>{
    ...group,
    'encounterId': encounterId,
    'tokens': [
      for (final t in roster)
        {
          ...t,
          if (t['side'] == 'enemy') ...{
            'name': '???',
            'monsterBookId': 'orea_gambio',
            'currentHp': 122,
            'maxHp': 130,
          },
        },
    ],
  };
  if (guest) {
    state.modalitaMaster = false;
    state.realtimeService = _Transport();
    state.realtimeVisibleInitiativeSnapshot = shared;
    state.realtimeSelectedEncounterId = encounterId;
  }
  void update(VoidCallback f) => state.updateOculumHomeUi(f);
  update(() {
    state.paginaCorrente = 0;
    state.activeGameMod = '';
    state.temiOldSchool = false;
    state.nuovoDesignOculum = 'cattedrale';
    state.referenceSheetSection = 'general';
    state.datiCaricati = true;
  });
  await tester.pump();
  final launch = find.byKey(ValueKey('eiva_open_$encounterId'));
  expect(launch, findsNothing);
  update(() => (guest ? shared : group)['fightStarted'] = true);
  state.notifyActiveSheetSummaryChanged();
  await tester.pump();
  expect(launch, findsWidgets);
  await tester.ensureVisible(launch.first);
  await tester.tap(launch.first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 410));
  expect(find.byType(EivaStage), findsOneWidget);
  if (guest) {
    tester.view.physicalSize = const Size(390, 844);
    await tester.pump();
  }
  EivaStage scene() => tester.widget<EivaStage>(find.byType(EivaStage));
  expect(scene().viewerTeam, 'team:blue');
  final enemy = scene().actors.firstWhere((f) => f.id == 'ENEMY');
  expect(enemy.name, guest ? '???' : 'Provocatore');
  if (guest) {
    expect(enemy.hp, isNull);
    expect(enemy.art, isNull);
    expect(scene().setBackdrop, isNull);
  }
  expect(
    find.byKey(const ValueKey('eiva_next')),
    guest ? findsNothing : findsOneWidget,
  );
  expect(scene().active, owner);
  final music = fightSettings.music;
  final fx = fightSettings.fx;
  addTearDown(() {
    fightSettings.music = music;
    fightSettings.fx = fx;
  });
  fightSettings.music = 0;
  fightSettings.fx = 0;

  return (state, p, owner, encounterId, group, roster, shared);
}

void main() {
  setUp(() {
    // mountFight skips application startup and preference hydration.
    final previous = oculumFightGraphicsEnabled.value;
    oculumFightGraphicsEnabled.value = true;
    addTearDown(() => oculumFightGraphicsEnabled.value = previous);
  });

  testWidgets(
    'Un ripristino offline con ID identici revoca anche i comandi Fight aperti',
    (tester) async {
      final (state, p, owner, encounter, _, _, _) = await openEivaForTest(
        tester,
        false,
        campaignId: 'stessa-campagna',
      );
      final data =
          jsonDecode(jsonEncode(p.campaignSnapshot())) as Map<String, dynamic>;
      Future<void> reload({bool replaceStore = false}) async {
        state.updateOculumHomeUi(() {
          p.loadCampaign(data, replaceStore: replaceStore);
        });
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 410));
        expect(state.activeCampaignId, 'stessa-campagna');
        expect(state.selectedMasterInitiativeGroupId, encounter);
        expect(p.ownerTag(), owner);
        expect(
          state.masterInitiativeGroups.first['fightInstanceId'],
          'active-1',
        );
        expect(state.masterInitiativeGroups.first['fightStarted'], isTrue);
      }

      // Reloading the current campaign alone is not a change of identity.
      await reload();
      final fight = find.byType(EivaStage, skipOffstage: false);
      expect(fight, findsOneWidget);
      final previous = tester.widget<EivaStage>(fight);
      await tester.tap(find.byKey(const ValueKey('eiva_actions')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 410));
      final menu = find.byType(BottomSheet, skipOffstage: false);
      expect(menu, findsOneWidget);
      expect(find.text('Attacca un bersaglio'), findsWidgets);
      await reload(replaceStore: true);
      expect(fight, findsNothing);
      expect(menu, findsNothing);
      previous.onTap(previous.actors.firstWhere((f) => f.id == owner));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 410));
      expect(menu, findsNothing);
      expect(tester.takeException(), isNull);
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Due account sullo stesso dispositivo e sulla stessa scheda conservano colori separati',
    (tester) async {
      final auth = OculumAuthService.instance.stateNotifier;
      final previous = auth.value;
      addTearDown(() => auth.value = previous);
      void signIn(String id, {bool offline = false}) {
        auth.value = OculumAuthState(
          isAuthenticated: true,
          isGuest: false,
          isLoading: false,
          userId: id,
          provider: 'email',
          isOffline: offline,
        );
      }

      const a = 'private-account-a', b = 'private-account-b';
      signIn(a);
      final (state, p, owner, encounter, group, _, _) = await openEivaForTest(
        tester,
        false,
      );
      EivaStage scene() => tester.widget<EivaStage>(find.byType(EivaStage));
      Future<void> tap(Finder what) async {
        await tester.ensureVisible(what);
        await tester.pump(const Duration(milliseconds: 330));
        await tester.tap(what);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 410));
      }

      final scopeA = scene().inkScope;
      final paintKey = scene().teamInkKey!('team:blue');
      final original = fightSettings.look(scopeA);
      addTearDown(
        () => fightSettings.setLook(scopeA, original, inMemory: true),
      );
      await tap(find.byTooltip('Colori del Fight'));
      await tap(find.byKey(const ValueKey('ink_pair_Ghiaccio')));
      await tap(find.byKey(const ValueKey('ink_apply')));
      final saved = fightSettings.look(scopeA);
      expect(saved.teams[paintKey]!.first.toARGB32(), 0xffb2ecff);
      signIn(a, offline: true);
      await tester.pump();
      expect(scene().inkScope, scopeA);
      await tap(find.byTooltip('Grafica e suoni'));
      expect(find.byType(BottomSheet), findsOneWidget);
      Future<void> switchUser(String id) async {
        signIn(id);
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 410));
        expect(find.byType(EivaStage, skipOffstage: false), findsNothing);
        expect(find.byType(BottomSheet, skipOffstage: false), findsNothing);
        state.updateOculumHomeUi(() {});
        state.notifyActiveSheetSummaryChanged();
        await tester.pump();
        await tap(find.byKey(ValueKey('eiva_open_$encounter')).first);
      }

      await switchUser(b);
      expect(scene().inkScope, isNot(scopeA));
      expect(fightSettings.look(scene().inkScope).empty, isTrue);
      expect(scene().teamInkKey!('team:blue'), isNot(paintKey));
      await switchUser(a);
      expect(scene().inkScope, scopeA);
      expect(fightSettings.look(scopeA), same(saved));
      final prefs = (await SharedPreferences.getInstance()).getString(
        FightSettings.key,
      )!;
      for (final value in [a, b, owner, encounter, 'team:blue']) {
        expect(prefs.contains(value), isFalse);
      }
      expect(jsonEncode(group).contains(scopeA), isFalse);
      expect(tester.takeException(), isNull);
      await closeFixture(tester, p);
    },
  );
  for (final guest in [false, true]) {
    for (final path in [
      'Grafica e suoni',
      'Codice HEX',
      'Colore personale dallo stendardo',
      if (!guest) ...['Sfondo del Master', 'Squadre annidate'],
    ]) {
      testWidgets(
        'Eiva conserva i colori privati e chiude $path a fine sessione (guest $guest)',
        (tester) async {
          final (state, p, owner, _, group, _, shared) = await openEivaForTest(
            tester,
            guest,
          );
          EivaStage scene() => tester.widget<EivaStage>(find.byType(EivaStage));
          final scope = scene().inkScope;
          final key = scene().teamInkKey!('team:blue');
          final data = guest ? shared : group;
          final before = jsonEncode(data['tokens']);
          final original = scene().actors.firstWhere((m) => m.id == owner);
          final oldLook = fightSettings.look(scope);
          addTearDown(
            () => fightSettings.setLook(scope, oldLook, inMemory: true),
          );
          Future<void> tap(Finder what) async {
            await Scrollable.ensureVisible(tester.element(what), alignment: .5);
            await tester.pump(const Duration(milliseconds: 380));
            await tester.tap(what);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 420));
          }

          await tap(find.byTooltip('Colori del Fight'));
          await tap(find.byKey(const ValueKey('ink_pair_Iris')));
          await tap(find.byKey(const ValueKey('ink_apply')));
          expect(jsonEncode(data['tokens']), before);
          expect(
            fightSettings.look(scope).teams[key]!.first.toARGB32(),
            0xffdba8ff,
          );
          expect(
            scene().actors.firstWhere((m) => m.id == owner).color,
            original.color,
          );
          expect(
            scene().actors.firstWhere((m) => m.id == owner).team,
            'team:blue',
          );
          expect(
            find.byKey(const ValueKey('eiva_teams')),
            guest ? findsNothing : findsOneWidget,
          );
          expect(jsonEncode(data), isNot(contains(scope)));
          expect(jsonEncode(data), isNot(contains(key)));
          state.updateOculumHomeUi(() {
            if (guest) {
              shared['activeIndex'] = 1;
            } else {
              state.masterInitiativeActiveIndex = 1;
            }
          });
          state.notifyActiveSheetSummaryChanged();
          await tester.pump();
          await tester.pump();
          expect(scene().active, 'ENEMY');
          expect(scene().inkScope, scope);
          expect(scene().viewerTeam, 'team:blue');
          expect(scene().teamInkKey!('team:blue'), key);
          final persisted = FightSettings();
          await persisted.load();
          expect(
            persisted.look(scope).teams[key]!.first.toARGB32(),
            0xffdba8ff,
          );

          switch (path) {
            case 'Codice HEX':
              await tap(find.byTooltip('Colori del Fight'));
              await tap(find.byKey(const ValueKey('ink_pair_Ambra')));
              await tap(find.byKey(const ValueKey('ink_hex')));
              expect(
                find.byKey(const ValueKey('ink_hex_text')),
                findsOneWidget,
              );
            case 'Squadre annidate':
              await tap(find.byKey(const ValueKey('eiva_teams')));
              await tap(
                find.byKey(const ValueKey('reference_fight_team_edit_enemy')),
              );
              expect(
                find.byKey(const ValueKey('eiva_shared_notice')),
                findsOneWidget,
              );
            case 'Colore personale dallo stendardo':
              await tap(find.byKey(const ValueKey('eiva_team_enemy')));
              expect(find.textContaining('SOLO PER TE'), findsOneWidget);
              expect(
                find.byKey(const ValueKey('reference_fight_team_name')),
                findsNothing,
              );
              await tap(find.byKey(const ValueKey('ink_pair_Ambra')));
              await tap(find.byKey(const ValueKey('ink_apply')));
              expect(
                fightSettings.look(scope).teams[scene().teamInkKey!('enemy')],
                isNotNull,
              );
              expect(
                fightSettings.look(scope).teams[key]!.first.toARGB32(),
                0xffdba8ff,
              );
              expect(jsonEncode(data['tokens']), before);
              await tap(find.byKey(const ValueKey('eiva_team_enemy')));
            default:
              await tap(find.byTooltip(path));
              expect(find.text(path), findsWidgets);
          }
          state.updateOculumHomeUi(() {
            if (guest) {
              (shared['tokens'] as List).first['outsideFight'] = true;
            } else {
              group['fightInstanceId'] = 'another';
            }
          });
          state.notifyActiveSheetSummaryChanged();
          await tester.pump();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 410));
          expect(find.byType(EivaStage, skipOffstage: false), findsNothing);
          expect(find.byType(BottomSheet, skipOffstage: false), findsNothing);
          expect(
            find.byKey(const ValueKey('ink_hex_text'), skipOffstage: false),
            findsNothing,
          );
          expect(
            find.byKey(
              const ValueKey('reference_fight_team_name'),
              skipOffstage: false,
            ),
            findsNothing,
          );
          expect(
            find.text('Sfondo del Master', skipOffstage: false),
            findsNothing,
          );
          expect(
            fightSettings.look(scope).teams[key]!.first.toARGB32(),
            0xffdba8ff,
          );
          expect(
            find.byKey(
              const ValueKey('reference_fight_team_add'),
              skipOffstage: false,
            ),
            findsNothing,
          );
          expect(group['eivaField'], isNull);
          expect(tester.takeException(), isNull);
          if (guest) state.realtimeService = null;
          await closeFixture(tester, p);
        },
      );
    }
    testWidgets(
      'Eiva opens only for a running fight, isolates receipts, reacts and closes (guest $guest)',
      (tester) async {
        final (state, p, owner, encounterId, group, roster, shared) =
            await openEivaForTest(tester, guest);
        void update(VoidCallback f) => state.updateOculumHomeUi(f);
        EivaStage scene() => tester.widget<EivaStage>(find.byType(EivaStage));
        final enemy = scene().actors.firstWhere((f) => f.id == 'ENEMY');
        final manage = find.byKey(const ValueKey('eiva_teams'));
        final flag = find.byKey(const ValueKey('eiva_team_enemy'));
        expect(manage, guest ? findsNothing : findsOneWidget);
        expect(tester.widget<InkWell>(flag).onTap, isNotNull);
        Fighter foe() => scene().actors.firstWhere((f) => f.id == 'ENEMY');
        if (guest) {
          update(() {
            shared['fightTeams'] = [
              {
                'id': 'enemy',
                'name': 'Figli della Marea',
                'colorArgb': Colors.redAccent.toARGB32(),
              },
            ];
            (shared['tokens'] as List)[1]['teamName'] = 'Nome obsoleto';
          });
          state.notifyActiveSheetSummaryChanged();
          await tester.pump();
          expect(foe().teamName, 'Figli della Marea');
          expect(foe().name, '???');
        } else {
          Future<void> tap(Finder target) async {
            await tester.ensureVisible(target.first);
            await tester.tap(target.first);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 390));
          }

          await tap(manage);
          await tap(
            find.byKey(const ValueKey('reference_fight_team_edit_enemy')),
          );
          final input = find.byKey(const ValueKey('reference_fight_team_name'));
          await tester.enterText(input, '  Figli   della Marea  ');
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 220));
          final save = find.widgetWithText(FilledButton, 'Salva');
          final label = find.descendant(of: save, matching: find.text('Salva'));
          final foreground = DefaultTextStyle.of(tester.element(label))
              .style.color!.computeLuminance();
          final background = tester.widget<Material>(
            find.ancestor(of: label, matching: find.byType(Material)).first,
          ).color!.computeLuminance();
          final contrast = (background + .05) / (foreground + .05);
          expect(contrast, greaterThanOrEqualTo(4.5));
          await tap(save);
          await tap(find.widgetWithText(TextButton, 'Chiudi'));
          expect(foe().teamName, 'Figli della Marea');
          expect(foe().team, 'enemy');
          expect(foe().color.toARGB32(), enemy.color.toARGB32());
          final data = p.publicEncounter(group);
          final publicFoe = (data['tokens'] as List)
              .whereType<Map>()
              .firstWhere((m) => m['id'] == 'ENEMY');
          expect(publicFoe['teamName'], 'Figli della Marea');
          expect(publicFoe['side'], 'enemy');
          expect(
            (data['fightTeams'] as List).single['name'],
            'Figli della Marea',
          );
          await tap(manage);
          expect(
            find.byKey(const ValueKey('reference_fight_team_edit_neutral')),
            findsOneWidget,
          );
          await tap(find.widgetWithText(TextButton, 'Chiudi'));
        }
        expect(scene().active, owner);
        expect(scene().events, isEmpty);
        final packet = <String, dynamic>{
          'id': 'attack1',
          'scope': p.permissionScope,
          'encounterId': encounterId,
          'sourceTag': 'ENEMY',
          'targetTag': owner,
          'attack': 13,
          'element': 'Ghiaccio',
          'defense': 30,
          'defenseNatural': 20,
          'defenseChoice': 'riflessi',
          'status': 'resolved',
          'outcome': 'avoided',
          'sourceFightInstance': 'active-1',
          'targetFightInstance': 'active-1',
        };
        update(() {
          state.onlineCombatRequests.addAll(<String, Map<String, dynamic>>{
            'attack1': packet,
            'stale': {...packet, 'id': 'stale', 'sourceFightInstance': 'old'},
            'other': {...packet, 'id': 'other', 'scope': 'wrong room'},
            'cross': {...packet, 'id': 'cross', 'encounterId': 'other'},
          });
        });
        await tester.pump();
        await tester.pump();
        expect(scene().events.map((b) => b.id), ['attack1']);
        expect(scene().events.single.contact, Contact.dodge);
        expect(scene().events.single.element, 'gelo');
        expect(packet['element'], 'Ghiaccio');
        expect(scene().active, owner);
        await tester.pump(const Duration(milliseconds: 900));
        await tester.pump(const Duration(milliseconds: 950));
        Map<String, dynamic> receipt(String id, String to, int amount) => {
          'id': id,
          'kind': 'heal',
          'requestId': 'one-cast',
          'helperTag': 'OTHER',
          'beneficiaryTag': to,
          'amount': amount,
          'hpBefore': 25,
          'hpMax': 60,
          'fightInstanceId': 'active-1',
        };
        update(() {
          final entries = [
            receipt('one', owner, 6),
            receipt('one', owner, 6),
            receipt('two', 'PARTNER', 8),
            receipt('overflow', owner, 99),
            receipt('zero', owner, 0),
            {...receipt('stale', owner, 4), 'fightInstanceId': 'other'},
          ];
          (guest ? shared : group)['rewardSupportHistory'] = entries;
          if (guest) {
            final sheet = state.schedePersonaggio[state.schedaCorrente];
            sheet['planarRuntime']['rewardSupportOutbox'] = {
              for (final r in entries)
                r['id']: {
                  ...r,
                  'scope': p.permissionScope,
                  'encounterId': encounterId,
                  'helpMode': 'reward_receipt',
                  'sourceTag': 'OTHER',
                  'targetTag': r['beneficiaryTag'],
                  'effectType': 'cura',
                  'rewardSupportKind': 'heal',
                  'receiptFor': r['requestId'],
                },
            };
          }
        });
        await tester.pump();
        await tester.pump();
        final heals = scene().events.where((b) => b.kind == Strike.heal);
        expect(heals.map((b) => b.healed), guest ? [6] : [6, 8]);
        expect(
          heals.every((b) => b.element == 'cura' && b.from == 'OTHER'),
          isTrue,
        );
        expect(heals.first.to, owner);
        expect(scene().active, owner);
        await tester.pump(const Duration(milliseconds: 1700));
        update(() {
          state.onlineCombatRequests['fangs'] = <String, dynamic>{
            ...packet,
            'id': 'fangs',
            'sourceTag': owner,
            'targetTag': 'ENEMY',
            'outcome': 'full',
            'attack': 26,
            'defense': 9,
            'defenseNatural': 2,
            'vampirismClaimed': true,
            'vampirismHealing': 3,
            'damageReceipt': {'hpLost': 18},
          };
        });
        await tester.pump();
        await tester.pump();
        final drain = scene().events.singleWhere((b) => b.id == 'drain:fangs');
        expect(drain.healed, 3);
        expect(drain.to, owner);
        expect(drain.from, 'ENEMY');
        expect(drain.kind, Strike.heal);
        await tester.pump(const Duration(milliseconds: 1700));
        state.dadoOverlay = '13+25=38';
        state.mostraOverlayDado = true;
        state.dadoOverlayMostraRisultato = true;
        state.dadoOverlayDismissibile = true;
        state.showDiceAboveCurrentRoute();
        await tester.pump();
        final bounds = tester.getRect(
          find.byKey(const ValueKey('eiva_overlay_die')),
        );
        final reserved = tester
            .getRect(find.byKey(const ValueKey('eiva_roll_slot')))
            .inflate(1);
        expect(
          reserved.contains(bounds.topLeft),
          isTrue,
          reason: '$reserved / $bounds',
        );
        expect(
          reserved.contains(bounds.bottomRight),
          isTrue,
          reason: '$reserved / $bounds',
        );
        expect(
          bounds.overlaps(tester.getRect(find.byTooltip('Grafica e suoni'))),
          isFalse,
        );
        expect(bounds.right, lessThan(tester.view.physicalSize.width));
        expect(bounds.left, greaterThan(tester.view.physicalSize.width * .5));
        expect(bounds.bottom, lessThan(tester.view.physicalSize.height - 50));
        await tester.tapAt(bounds.center);
        await tester.pump();
        expect(state.mostraOverlayDado, false);
        expect(find.byKey(const ValueKey('eiva_roll_slot')), findsNothing);
        expect(find.byKey(const ValueKey('eiva_overlay_die')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('eiva_actions')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 390));
        expect(find.text('Attacca un bersaglio'), findsWidgets);
        expect(tester.takeException(), isNull);
        Navigator.of(tester.element(find.byType(EivaStage))).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 390));
        update(() {
          if (guest) {
            shared['activeIndex'] = 1;
          } else {
            state.masterInitiativeActiveIndex = 1;
          }
        });
        state.notifyActiveSheetSummaryChanged();
        await tester.pump();
        expect(scene().active, 'ENEMY');
        expect(scene().viewerTeam, 'team:blue');
        final player = (guest ? shared['tokens'] as List : roster).first as Map;
        update(() => player['fightTeamId'] = 'team:green');
        state.notifyActiveSheetSummaryChanged();
        await tester.pump();
        expect(scene().viewerTeam, 'team:green');
        expect(scene().active, 'ENEMY');
        update(() {
          player['hidden'] = true;
          if (guest) shared['activeIndex'] = 0;
        });
        state.notifyActiveSheetSummaryChanged();
        await tester.pump();
        expect(scene().viewerTeam, isNull);
        if (guest) {
          expect(scene().actors.any((actor) => actor.id == owner), isFalse);
          expect(scene().active, isEmpty);
        }
        update(() {
          player.remove('hidden');
          if (guest) shared['activeIndex'] = 1;
        });
        state.notifyActiveSheetSummaryChanged();
        await tester.pump();
        expect(scene().viewerTeam, 'team:green');
        final participants = find.byKey(const ValueKey('eiva_participants'));
        if (guest) {
          await tester.tap(participants);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 390));
          final list = find.byKey(const ValueKey('eiva_roster'));
          final item = find.byKey(const ValueKey('eiva_participant_ENEMY'));
          expect(list, findsOneWidget);
          expect(
            find.descendant(of: item, matching: find.text('???')),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: item,
              matching: find.textContaining('Figli della Marea'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(of: item, matching: find.textContaining('PV')),
            findsNothing,
          );
          expect(
            find.descendant(of: item, matching: find.textContaining('122')),
            findsNothing,
          );
          expect(
            find.descendant(of: list, matching: find.textContaining('PV')),
            findsWidgets,
          );
          final stale = tester.widget<ListTile>(item).onTap!;
          final sharedTokens = shared['tokens'] as List;
          const fullName =
              'Guaritrice delle Lanterne della Soglia del Crepuscolo';
          update(() {
            sharedTokens[1]['hidden'] = true;
            sharedTokens[2]['name'] = fullName;
          });
          state.notifyActiveSheetSummaryChanged();
          await tester.pump();
          expect(item, findsNothing);
          expect(
            find.descendant(of: list, matching: find.text(fullName)),
            findsOneWidget,
          );
          stale();
          await tester.pump();
          expect(list, findsOneWidget);
          update(() => sharedTokens[1].remove('hidden'));
          state.notifyActiveSheetSummaryChanged();
          await tester.pump();
          await tester.tap(item);
        } else {
          await tester.tap(find.byKey(const ValueKey('ENEMY')).first);
        }
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 390));
        expect(
          find.text('Gestisci partecipante'),
          guest ? findsNothing : findsWidgets,
        );
        expect(find.text('Attacca'), findsWidgets);
        Navigator.of(tester.element(find.byType(EivaStage))).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 390));
        if (!guest) {
          await tester.tap(find.byTooltip('Sfondo del Master'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 390));
          await tester.tap(find.text('La chiusa di Eiva'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 390));
          expect(group['eivaField'], 'eiva');
          expect(p.publicEncounter(group)['eivaField'], 'eiva');
          expect(scene().backdrop, isNotNull);
          final masked = <String, dynamic>{
            ...group,
            'eivaField': '/private/path',
            'tokens': [
              {
                'id': 'UNKNOWN',
                'name': 'Nascosto',
                'type': 'Mostro',
                'side': 'enemy',
                'potenzaTotale': 999,
              },
              {
                'id': 'KNOWN',
                'name': 'Noto',
                'nameRevealed': true,
                'type': 'Mostro',
                'side': 'enemy',
                'potenzaTotale': 99,
              },
              {
                'id': 'WEAK',
                'name': 'Debole',
                'nameRevealed': true,
                'type': 'Mostro',
                'side': 'enemy',
                'potenzaTotale': 12,
              },
              for (final hidden in [true, false])
                {
                  'id': 'HIDDEN-$hidden',
                  'name': 'Assente',
                  'nameRevealed': true,
                  'type': 'Mostro',
                  'side': 'enemy',
                  if (hidden) 'hidden': true else 'visible': false,
                  'potenzaTotale': 5000,
                },
            ],
          };
          final summary = p.publicEncounter(masked);
          expect(summary.containsKey('eivaField'), false);
          expect(summary['eivaMonster'], 'KNOWN');
          expect(
            (summary['tokens'] as List).where((t) => t['hidden'] == true),
            hasLength(2),
          );
          update(() => player['outsideFight'] = true);
          state.notifyActiveSheetSummaryChanged();
          await tester.pump();
          expect(scene().viewerTeam, isNull);
          expect(scene().active, 'ENEMY');
          update(() => player.remove('outsideFight'));
          state.notifyActiveSheetSummaryChanged();
          await tester.pump();
        }
        // A confirmed death can arrive many turns after the first fall.
        final victim = (guest ? shared['tokens'] as List : roster)[1] as Map;
        update(() {
          victim.addAll(<String, dynamic>{
            'name': 'Provocatore',
            'status': 'downed',
            if (!guest)
              'eyeMemoryFinalHit': {
                'attackId': 'cut',
                'killerTag': owner,
                'fightInstanceId': 'active-1',
              },
          });
          state.onlineCombatRequests['cut'] = <String, dynamic>{
            ...packet,
            'id': 'cut',
            'sourceTag': owner,
            'targetTag': 'ENEMY',
            'element': 'fisico_taglio',
            'defense': 5,
            'defenseNatural': 2,
            'outcome': 'full',
            'damageReceipt': {'targetDownedByHit': true, 'hpLost': 13},
          };
        });
        state.notifyActiveSheetSummaryChanged();
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));
        final slash = find.byKey(const ValueKey('eiva_finish_cut'));
        expect(foe().downed, isTrue);
        expect(foe().finalHitId, isNull);
        expect(slash, findsNothing);
        update(() {
          victim['status'] = 'dead';
          if (guest) victim['eivaFinalHitId'] = 'cut';
        });
        state.notifyActiveSheetSummaryChanged();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 380));
        expect(foe().dead, isTrue);
        expect(foe().finalHitId, 'cut');
        expect(slash, findsOneWidget);
        expect(scene().events.where((b) => b.id == 'cut'), hasLength(1));
        if (guest) {
          final decorative = oculumGraphicsEnabled.value;
          oculumFightGraphicsEnabled.value = false;
          await tester.pump();
          expect(slash, findsNothing);
          expect(find.byKey(const ValueKey('eiva_memorial')), findsOneWidget);
          expect(foe().dead, isTrue);
          expect(oculumGraphicsEnabled.value, decorative);
          oculumFightGraphicsEnabled.value = true;
          await tester.pump();
          expect(slash, findsNothing);
        }
        await tester.pump(const Duration(seconds: 2));
        expect(slash, findsNothing);
        expect(find.byKey(const ValueKey('eiva_memorial')), findsOneWidget);
        // The attacking sheet can act out of turn. The actual planner emits
        // one independently resolved packet per target, even on a single Open.
        final open = <String, dynamic>{
          ...packet,
          'attackGroupId': 'cast',
          'sourceTag': 'OTHER',
          'statOpenId': 'oculum_meridian_50',
          'abilityName': 'Scarica del Meridiano',
          'baseAttack': false,
          'choice': 'vc',
          'element': 'Oculum',
          'damageTargetCount': 2,
          'damageTotal': 44,
          'outcome': 'full',
          'defense': 4,
          'defenseNatural': 2,
        };
        update(() {
          state.onlineCombatRequests.addAll(<String, Map<String, dynamic>>{
            'cast:0:$owner': {
              ...open,
              'id': 'cast:0:$owner',
              'targetTag': owner,
              'damageReceipt': {
                'oculumShieldLost': 9,
                'shieldLost': 13,
                'hpLost': 0,
              },
              'damageDisplayImpact': {
                'oculumShieldLost': 9,
                'oculumShieldBroken': true,
                'shieldLost': 13,
                'shieldBroken': true,
                'hpLost': 0,
              },
            },
            'cast:1:PARTNER': {
              ...open,
              'id': 'cast:1:PARTNER',
              'targetTag': 'PARTNER',
              'damageReceipt': {'shieldLost': 5, 'hpLost': 17},
            },
            for (final instance in ['old', 'active-1'])
              'secondary-$instance':
                  {
                      ...packet,
                      'id': 'secondary-$instance',
                      'kind': 'guardian_secondary',
                      'guardianSecondaryEvent': true,
                      'creatorTag': 'ENEMY',
                      'guardianSecondaryFightInstanceId': instance,
                      'guardianSecondaryReceipt': {'hpLost': 7},
                      'lunarGuardianEruption': true,
                      'element': 'buio',
                      'outcome': 'full',
                    }
                    ..remove('sourceFightInstance')
                    ..remove('targetFightInstance'),
          });
        });
        await tester.pump();
        await tester.pump();
        final cast = scene().events.where((b) => b.id.startsWith('cast:'));
        expect(cast.map((b) => b.to), [owner, 'PARTNER']);
        expect(
          cast.every((b) => b.from == 'OTHER' && b.element == 'oculum'),
          isTrue,
        );
        expect(cast.every((b) => b.kind == Strike.open), isTrue);
        expect(cast.first.hp, 0);
        expect(cast.first.wards.map((w) => w.purple), [true, false]);
        expect(cast.first.wards.every((w) => w.broken), isTrue);
        expect(cast.last.wards.single.broken, isFalse);
        expect(cast.last.hp, 17);
        final followup = scene().events.singleWhere(
          (b) => b.id.startsWith('secondary-'),
        );
        expect(followup.id, 'secondary-active-1');
        expect(followup.element, 'oscuro');
        expect(followup.kind, Strike.bolt);
        expect(state.onlineCombatRequests['cast:1:PARTNER']['isOpen'], isNull);
        await tester.tap(
          guest ? participants : find.byKey(const ValueKey('eiva_actions')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 390));
        expect(find.byType(BottomSheet), findsOneWidget);
        update(() {
          if (guest) {
            (shared['tokens'] as List).first['outsideFight'] = true;
          } else {
            group['fightInstanceId'] = 'new';
          }
        });
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 410));
        expect(find.byType(EivaStage), findsNothing);
        expect(find.byType(BottomSheet), findsNothing);
        if (guest) {
          state.realtimeService = null;
        }
        await closeFixture(tester, p);
      },
    );
  }
}
