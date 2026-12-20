import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/settings.dart';
import 'package:oculum/fight/stage.dart';
import 'package:oculum/main.dart'
    show OculumGraphicsOptions, oculumFightGraphicsEnabled;
import 'package:oculum/services/oculum_auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'oculum_eiva_integration_test.dart' show openEivaForTest;
import 'oculum_october27_resources_test.dart' show closeFixture;

EivaStage _scene(WidgetTester t) => t.widget<EivaStage>(find.byType(EivaStage));

Future<void> _frame(WidgetTester t) async {
  await t.pump();
  await t.pump();
  await t.pump(const Duration(milliseconds: 430));
  await t.pump();
}

Future<void> _tap(WidgetTester t, Finder what) async {
  final target = what.first;
  await Scrollable.ensureVisible(t.element(target), alignment: .5);
  await t.pump(const Duration(milliseconds: 350));
  expect(target.hitTestable(), findsOneWidget);
  await t.tap(target);
  await _frame(t);
}

Finder _key(String key) => find.byKey(ValueKey(key));

void _account(String id) {
  OculumAuthService.instance.stateNotifier.value = OculumAuthState(
    isAuthenticated: true,
    isGuest: false,
    isLoading: false,
    userId: id,
    provider: 'email',
    isOffline: true,
  );
}

void _restoreLookAfterTest(String scope) {
  final original = fightSettings.look(scope);
  addTearDown(() => fightSettings.setLook(scope, original, inMemory: true));
}

void main() {
  setUp(() {
    final auth = OculumAuthService.instance.stateNotifier;
    final previous = auth.value;
    final graphics = oculumFightGraphicsEnabled.value;
    _account('palette-account-A');
    oculumFightGraphicsEnabled.value = true;
    addTearDown(() {
      auth.value = previous;
      oculumFightGraphicsEnabled.value = graphics;
    });
  });

  for (final guest in [false, true]) {
    testWidgets(
      'Tre squadre e neutrali · ripristino parziale e totale isolato per campagna (ospite $guest)',
      (t) async {
        final (state, p, owner, encounter, group, roster, shared) =
            await openEivaForTest(t, guest);
        final data = guest ? shared : group;
        final tokens = guest ? shared['tokens'] as List : roster;
        tokens.last['fightTeamId'] = 'neutral';
        tokens.last['side'] = 'neutral';
        if (!guest) p.recordCurrentEncounter();
        state.notifyActiveSheetSummaryChanged();
        await _frame(t);
        final original = jsonEncode(data);
        final stage = _scene(t);
        final teams = stage.actors.map((a) => a.team).toSet();
        expect(
          teams,
          unorderedEquals(['enemy', 'ally', 'team:blue', 'neutral']),
        );
        final scope = stage.inkScope;
        final enemy = stage.teamInkKey!('enemy');
        final neutral = stage.teamInkKey!('neutral');
        _restoreLookAfterTest(scope);
        final campaign = state.activeCampaignId as String;

        await _tap(t, find.byTooltip('Colori del Fight'));
        await _tap(t, _key('ink_scene_Eclissi'));
        await _tap(t, _key('ink_field'));
        await _tap(t, _key('ink_source_colour'));
        await _tap(t, _key('ink_apply'));
        final look = fightSettings.look(scope);
        expect(look.base, isNotNull);
        expect(look.teams.keys, unorderedEquals(teams.map(stage.teamInkKey!)));
        expect(look.source, 'colour');
        expect(jsonEncode(data), original);
        final fresh = FightSettings();
        await fresh.load();
        expect(fresh.look(scope).encode(), look.encode());
        final save = jsonEncode([p.snapshot(), p.campaignSnapshot(), data]);
        for (final personalKey in [scope, ...look.teams.keys]) {
          expect(save, isNot(contains(personalKey)));
        }
        final visual = (await SharedPreferences.getInstance()).getString(
          FightSettings.key,
        )!;
        expect(visual, isNot(contains(owner)));
        expect(visual, isNot(contains('palette-account-A')));

        Future<void> switchCampaign(String id) async {
          state.updateOculumHomeUi(() => state.activeCampaignId = id);
          state.notifyActiveSheetSummaryChanged();
          await _frame(t);
          expect(find.byType(EivaStage, skipOffstage: false), findsNothing);
          await _tap(t, _key('eiva_open_$encounter'));
        }

        await switchCampaign('palette-campaign-B');
        final other = _scene(t).inkScope;
        _restoreLookAfterTest(other);
        expect(fightSettings.look(other).empty, isTrue);
        await _tap(t, find.byTooltip('Colori del Fight'));
        await _tap(t, _key('ink_scene_Laguna'));
        await _tap(t, _key('ink_apply'));
        final second = fightSettings.look(other).encode();
        expect(second, isNot(equals(look.encode())));
        await switchCampaign(campaign);
        expect(_scene(t).inkScope, scope);
        expect(fightSettings.look(scope).encode(), look.encode());

        await _tap(t, find.byTooltip('Colori del Fight'));
        await _tap(t, _key('ink_team_enemy'));
        await _tap(t, _key('ink_reset'));
        await _tap(t, _key('ink_apply'));
        final partial = fightSettings.look(scope);
        expect(partial.teams, hasLength(3));
        expect(partial.teams, isNot(contains(enemy)));
        expect(partial.teams[neutral], look.teams[neutral]);
        expect(partial.base, look.base);

        await _tap(t, find.byTooltip('Colori del Fight'));
        await _tap(t, find.text('Colori originali'));
        await _tap(t, _key('ink_apply'));
        final reloaded = FightSettings();
        await reloaded.load();
        expect(reloaded.look(scope).empty, isTrue);
        expect(reloaded.look(other).encode(), second);
        expect(jsonEncode(data), original);
        expect(t.takeException(), isNull);
        if (guest) state.realtimeService = null;
        await closeFixture(t, p);
      },
    );
  }

  testWidgets(
    'Impostazioni esterne · il colore segue il profilo e il pannello scade al cambio account',
    (t) async {
      final (state, p, _, encounter, _, _, _) = await openEivaForTest(t, false);
      final a = _scene(t).inkScope;
      _restoreLookAfterTest(a);
      final originalTint = fightSettings.tint;
      final originalField = fightSettings.field;
      await t.binding.handlePopRoute();
      await _frame(t);
      expect(find.byType(EivaStage, skipOffstage: false), findsNothing);
      state.updateOculumHomeUi(() {
        state.settingsCategory = 'appearance';
        state.paginaCorrente = 11;
      });
      await _frame(t);
      final options = find.byType(OculumGraphicsOptions);
      if (options.evaluate().isEmpty) {
        final page = find.byKey(state.sheetScrollKey('settings') as Key);
        final scroll = find
            .descendant(of: page, matching: find.byType(Scrollable))
            .first;
        await t.scrollUntilVisible(options, 370, scrollable: scroll);
        await _frame(t);
      }
      String? scope() =>
          t.widget<OculumGraphicsOptions>(options).readInkScope!();
      expect(scope(), a);
      final open = find.text('Grafica e suoni del Fight');
      await _tap(t, open);
      await _tap(t, find.text('Colore'));
      await _tap(t, find.byTooltip('Rame'));
      expect(fightSettings.look(a).base!.first.toARGB32(), 0xff603628);
      expect(fightSettings.field, originalField);
      expect(fightSettings.tint, originalTint);
      final stale = t
          .widget<IconButton>(
            find.byWidgetPredicate(
              (w) => w is IconButton && w.tooltip == 'Bosco',
            ),
          )
          .onPressed!;
      _account('palette-account-B');
      stale();
      await _frame(t);
      expect(find.byType(BottomSheet, skipOffstage: false), findsNothing);
      final b = scope()!;
      _restoreLookAfterTest(b);
      expect(b, isNot(equals(a)));
      expect(fightSettings.look(a).base!.first.toARGB32(), 0xff603628);
      expect(fightSettings.look(b).empty, isTrue);

      // While a campaign is being restored the identity may temporarily be
      // unavailable. Never let a colour fall back to a device-wide write.
      final campaign = state.activeCampaignId as String;
      state.activeCampaignId = '';
      expect(scope(), isNull);
      await _tap(t, open);
      expect(find.text('Colore'), findsNothing);
      expect(
        find.textContaining('Apri una scheda in una campagna'),
        findsOneWidget,
      );
      await t.binding.handlePopRoute();
      await _frame(t);
      state.activeCampaignId = campaign;
      expect(scope(), b);

      await _tap(t, open);
      await _tap(t, find.text('Colore'));
      await _tap(t, find.byTooltip('Bosco'));
      await t.binding.handlePopRoute();
      await _frame(t);
      state.updateOculumHomeUi(() => state.paginaCorrente = 0);
      state.notifyActiveSheetSummaryChanged();
      await _frame(t);
      await _tap(t, _key('eiva_open_$encounter'));
      expect(_scene(t).inkScope, b);
      final fresh = FightSettings();
      await fresh.load();
      expect(fresh.look(b).base!.first.toARGB32(), 0xff204433);
      expect(fresh.look(a).base!.first.toARGB32(), 0xff603628);
      expect(fresh.field, originalField);
      expect(fresh.tint, originalTint);
      expect(t.takeException(), isNull);
      await closeFixture(t, p);
    },
  );
}
