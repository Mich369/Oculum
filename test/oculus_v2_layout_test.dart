import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/game/oculus_adventure_catalog.dart';
import 'package:oculum/services/oculum_auth_service.dart';
import 'package:oculum/services/oculum_realtime_service.dart';
import 'oculum_theme_effects_portrait_test.dart' show mountSheet;
import 'oculum_october27_resources_test.dart' show closeFixture;

class _Room extends OculumRealtimeService {
  _Room(String role)
    : super(
        roomId: 'room-test',
        playerName: 'utente',
        onEvent: (_, _) {},
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = role;
  }
  int sent = 0;
  @override
  Future<Map<String, dynamic>> assignSheetsToPlayer({
    required String transferId,
    required String targetUserId,
    required String campaignId,
    required String campaignName,
    required List<Map<String, dynamic>> sheets,
  }) async {
    sent++;
    throw StateError('La prova locale non effettua invii.');
  }

  bool online = true;
  @override
  bool get isConnected => online;
  @override
  String get authenticatedUserId => 'account-local-test';
  @override
  Future<void> dispose() async {
    online = false;
  }
}

Finder _key(String label) => find.byKey(ValueKey(label));
Future<void> _pump(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 380));
  await t.pump();
  expect(t.takeException(), isNull);
}

Future<void> _tap(WidgetTester t, Finder finder) async {
  expect(finder, findsOneWidget);
  await Scrollable.ensureVisible(t.element(finder), alignment: .5);
  await t.pump();
  await t.tap(finder);
  await _pump(t);
}

// Flutter mantiene l'orologio fittizio durante il test, mentre codifica e
// lettura locale passano dal worker e dalla directory isolata di mountSheet.
Future<void> _storage(
  WidgetTester t,
  OculumPerformanceProbe p,
  Future<void> Function() task,
) async {
  var done = false;
  Object? failure;
  await t.runAsync(() async {
    task().then(
      (_) => done = true,
      onError: (Object error) {
        failure = error;
        done = true;
      },
    );
  });
  final watch = Stopwatch()..start();
  while (!done) {
    p.cancelPendingSave();
    await t.pump(const Duration(milliseconds: 20));
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    if (watch.elapsed.inSeconds > 25) fail('Scrittura locale troppo lenta');
  }
  expect(failure, isNull);
}

Future<(dynamic, OculumPerformanceProbe)> _mount(
  WidgetTester t, {
  bool master = false,
  bool legacy = false,
}) async {
  final previous = oculumStartupRole;
  oculumStartupRole = master
      ? OculumStartupRole.master
      : OculumStartupRole.player;
  addTearDown(() => oculumStartupRole = previous);
  final s = await mountSheet(t, const Size(1440, 900));
  final p = OculumPerformanceProbe(s);
  await _storage(t, p, p.initialSheetLoad);
  if (master) {
    s.modalitaMaster = true;
    s.newCampaignNameController.text = 'Campagna di prova';
    await _storage(t, p, p.createCampaign);
    await _pump(t);
    expect(s.activeCampaignId, isNotEmpty);
  }
  final pg = legacy
      ? oculusDefaultCharacterData()
      : OculusV2.create(
          name: 'L’entità della lunga notte d’inverno',
          firstSkill: 1,
          specialties: OculusV2.subs.take(2).toList(),
        ).data;
  s.updateOculumHomeUi(() {
    s.modalitaMaster = master;
    s.activeGameMod = 'oculus';
    s.oculusModData = pg;
    s.paginaCorrente = 0;
    s.modalitaDesktop = true;
    s.gameModRevision.value++;
  });
  p.saveSheet();
  p.ensureSheetTags();
  await _pump(t);
  return (s, p);
}

void main() {
  testWidgets(
    'Ivo · il Mancino non può raddoppiare il gesto con lo stesso pulsante',
    (t) async {
      final (s, p) = await _mount(t, master: true);
      t.view.physicalSize = const Size(320, 640);
      await _pump(t);
      await _tap(t, _key('oc2-new'));
      await _tap(t, _key('oc2-group-0'));
      await _tap(t, _key('oc2-preset-riva-ivo'));
      await _tap(t, _key('oc2-first-0'));
      await _tap(t, _key('oc2-confirm'));
      expect(s.oculusModData['name'], 'Ivo d’Arven');
      await _tap(t, find.text('Clone · 2 d4'));
      expect(find.text('Fato'), findsNothing);
      final act = t.widget<FilledButton>(_key('oc2-act')).onPressed!;
      act();
      final first = s.oculusModData['roll'] as Map;
      expect(first['power'], 'Clone');
      expect(first['die'], 4);
      expect(first['force'], 4);
      act();
      await _pump(t);
      expect(s.oculusModData['roll'], same(first));
      expect(find.text('Clone già usato'), findsOneWidget);
      await _tap(t, _key('oc2-tab-1'));
      await _tap(t, _key('oc2-use-0-1'));
      expect(find.text('Dado della Skill · Oculum d6'), findsOneWidget);
      expect(find.text('Dado personale'), findsNothing);
      await _tap(t, _key('oc2-act'));
      final roll = s.oculusModData['roll'] as Map;
      expect(roll['die'], 6);
      expect(roll['power'], 'Fato');
      expect(find.text('Dado personale'), findsOneWidget);
      expect(s.oculusModData['tokenUsed'], isTrue);
      await closeFixture(t, p);
    },
  );

  testWidgets(
    'Da livello 3 a 4 · telefono, accesso alla conferma e due soli sottotratti',
    (t) async {
      final (s, p) = await _mount(t);
      s.oculusModData['level'] = 3;
      s.oculusModData['progress'] = 2;
      s.oculusModData['forceDie'] = 6;
      t.view.physicalSize = const Size(320, 640);
      await _pump(t);
      await _tap(t, _key('oc2-tab-2'));
      await _tap(t, _key('oc2-progress'));
      await _tap(t, find.widgetWithText(ChoiceChip, 'Materia'));
      await _tap(t, find.widgetWithText(ChoiceChip, 'Precisione'));
      final next = find.widgetWithText(FilledButton, 'Sali di livello');
      expect(t.widget<FilledButton>(next).onPressed, isNull);
      await _tap(t, find.widgetWithText(ChoiceChip, 'Riflessi'));
      await _tap(t, next);
      final pg = OculusV2.restore(p.snapshot()['oculusModData']);
      expect(pg.n('level'), 4);
      expect(pg.n('progress'), 0);
      expect(pg.n('forceDie'), 8);
      expect(pg.faces('Materia'), 6);
      expect(pg.faces('Precisione'), 6);
      expect(pg.faces('Riflessi'), 6);
      expect(pg.faces('Artigianato'), 4);
      expect(pg.talent(1)['rank'], 1);
      expect(pg.openUnlocked, isFalse);
      await closeFixture(t, p);
    },
  );

  testWidgets(
    'Nilo · copia di cenere, assegnazione e giocatore senza accesso ai modelli Master',
    (t) async {
      final (s, p) = await _mount(t, master: true);
      final nilo = oculusAdventureCharacters.singleWhere(
        (e) => e['id'] == 'hidenas-04',
      );
      final groups = oculusAdventureCharacters
          .map((c) => c['group'])
          .toSet()
          .toList();
      t.view.physicalSize = const Size(390, 844);
      await _pump(t);
      await _tap(t, _key('oc2-new'));
      await _tap(t, _key('oc2-group-${groups.indexOf(nilo['group'])}'));
      await t.enterText(_key('Cerca nome o ruolo'), "Nilo dell'Ultimo");
      await _pump(t);
      await _tap(t, _key('oc2-preset-hidenas-04'));
      await _tap(t, _key('oc2-first-0'));
      await _tap(t, _key('oc2-confirm'));
      expect(s.oculusModData['name'], nilo['name']);
      expect(s.oculusModData['ashCopy'], isTrue);
      expect(s.oculusModData['clone'], isFalse);
      expect(s.oculusModData['redImmune'], isFalse);
      await _tap(t, find.text('Chiama la copia'));
      await _tap(t, find.text('Usa').last);
      expect(s.oculusModData['ashActive'], true);
      expect(s.oculusModData['tokenUsed'], true);
      await _tap(t, _key('oc2-tab-1'));
      await _tap(t, _key('oc2-use-0-1'));
      await _tap(t, _key('oc2-act'));
      final roll = s.oculusModData['roll'] as Map;
      expect(roll['die'], 6);
      expect(roll['ash'], inInclusiveRange(1, 6));
      expect(roll['a'], roll['natural'] + roll['ash'] ~/ 2);
      expect(roll['force'], 6);
      expect(roll['b'], inInclusiveRange(1, 6));
      await _tap(t, _key('oc2-ash-hit'));
      expect(s.oculusModData['ashActive'], false);
      expect(find.text('Chiama la copia'), findsNothing);
      p.saveSheet();
      final body = p.assignmentBody(s.schedaCorrente);
      final received = oculumAssignedLocalSheet({
        'sheet_tag': p.ownerTag(),
        'room_id': 'stanza-test',
        'transfer_id': 'passaggio',
        'target_user_id': 'account-local-test',
      }, body);
      for (final key in [
        'group',
        'difficulty',
        'templateId',
        'modalitaMaster',
        'catalog',
        'masterNotes',
      ]) {
        expect((received['oculusModData'] as Map).containsKey(key), isFalse);
      }
      final auth = OculumAuthService.instance.stateNotifier;
      final original = auth.value;
      addTearDown(() => auth.value = original);
      auth.value = const OculumAuthState(
        isAuthenticated: true,
        isGuest: false,
        isLoading: false,
        userId: 'account-local-test',
        provider: 'email',
      );
      s.updateOculumHomeUi(() {
        oculumStartupRole = OculumStartupRole.player;
        s.modalitaMaster = false;
        s.schedePersonaggio[s.schedaCorrente] = received;
        p.load(received);
      });
      await _pump(t);
      expect(t.widget<FilledButton>(_key('oc2-act')).onPressed, isNotNull);
      expect(s.oculusModData['tokenUsed'], isTrue);
      expect(s.oculusModData['ashActive'], isFalse);
      await _tap(t, _key('oc2-tab-3'));
      expect(_key('oc2-kill'), findsNothing);
      expect(find.text('Assegna schede'), findsNothing);
      await _tap(t, _key('oc2-new'));
      for (final entry in groups.indexed) {
        expect(_key('oc2-group-${entry.$1}'), findsNothing);
        expect(find.text(entry.$2), findsNothing);
      }
      expect(_key('oc2-preset-hidenas-04'), findsNothing);
      expect(_key('oc2-difficulty-0'), findsNothing);
      await _tap(t, _key('oc2-custom'));
      expect(find.text('Memoria di Sé'), findsNothing);
      await closeFixture(t, p);
    },
  );

  testWidgets(
    'Telefono e PC · scheda libera, tiri reali, salvataggio, copia e assegnazione senza privilegi',
    (t) async {
      final (s, p) = await _mount(t);
      final oldTag = p.ownerTag();
      for (final size in [
        const Size(1440, 900),
        const Size(390, 844),
        const Size(320, 640),
      ]) {
        t.view.physicalSize = size;
        await _pump(t);
        for (var i = 0; i < 4; i++) {
          await _tap(t, _key('oc2-tab-$i'));
        }
        expect(_key('oc2-kill'), findsNothing);
      }
      await _tap(t, _key('oc2-new'));
      expect(_key('oc2-group-0'), findsNothing);
      await _tap(t, _key('oc2-custom'));
      expect(find.text('Memoria di Sé'), findsNothing);
      await t.enterText(_key('oc2-name'), 'Tessa');
      await _pump(t);
      for (final name in OculusV2.subs.take(2)) {
        await _tap(t, find.text(name));
      }
      expect(t.widget<FilledButton>(_key('oc2-confirm')).onPressed, isNull);
      await _tap(t, _key('oc2-first-2'));
      expect(t.widget<FilledButton>(_key('oc2-confirm')).onPressed, isNotNull);
      await _tap(t, _key('oc2-confirm'));
      expect(p.ownerTag(), isNot(oldTag));
      expect(s.oculusModData['name'], 'Tessa');
      expect(s.oculusModData['talents'][2]['rank'], 1);
      expect(s.inventario, isEmpty);
      await _tap(t, _key('oc2-act'));
      final saved = p.snapshot();
      expect(saved['oculusModData']['roll']['a'], inInclusiveRange(1, 4));
      expect(saved['oculusModData']['roll']['b'], inInclusiveRange(1, 4));
      s.oculusModData['talents'][2]['rank'] = 3;
      expect(saved['oculusModData']['talents'][2]['rank'], 1);
      p.load(jsonDecode(jsonEncode(saved)));
      p.saveSheet();
      expect(p.snapshot()['oculusModData'], saved['oculusModData']);
      final tag = p.ownerTag();
      await _storage(t, p, p.save);
      final raw = await t.runAsync(p.savedRaw);
      expect(raw, isNotNull);
      s.oculusModData['name'] = 'Modifica non salvata';
      await _storage(t, p, p.reloadSave);
      expect(p.ownerTag(), tag);
      expect(s.activeGameMod, 'oculus');
      expect(s.oculusModData, saved['oculusModData']);
      final body = p.assignmentBody(s.schedaCorrente);
      final assigned = oculumAssignedLocalSheet({
        'sheet_tag': p.ownerTag(),
        'room_id': 'room-fake',
        'transfer_id': 'transfer',
        'target_user_id': 'account-local-test',
      }, body);
      expect(assigned['oculusModData'], saved['oculusModData']);
      expect(assigned['oculusModData']['modalitaMaster'], isNull);
      final auth = OculumAuthService.instance.stateNotifier;
      final before = auth.value;
      addTearDown(() => auth.value = before);
      s.updateOculumHomeUi(() {
        s.schedePersonaggio[s.schedaCorrente] = assigned;
        p.load(assigned);
      });
      await _pump(t);
      expect(t.widget<FilledButton>(_key('oc2-act')).onPressed, isNull);
      auth.value = const OculumAuthState(
        isAuthenticated: true,
        isGuest: false,
        isLoading: false,
        userId: 'account-local-test',
        provider: 'email',
      );
      await _pump(t);
      expect(t.widget<FilledButton>(_key('oc2-act')).onPressed, isNotNull);
      await _tap(t, _key('oc2-new'));
      expect(_key('oc2-group-0'), findsNothing);
      await closeFixture(t, p);
    },
  );
  testWidgets(
    'Edizione precedente · la conversione richiede conferma e una nuova identità',
    (t) async {
      final (s, p) = await _mount(t, legacy: true);
      s.oculusModData['name'] = 'Iris';
      s.oculusModData['extra'] = {
        'elenco': [1, 2],
      };
      s.oculusModData['level'] = 6;
      s.oculusModData['forceDie'] = 8;
      s.oculusModData['life'] = 1;
      p.saveSheet();
      final index = s.schedaCorrente as int;
      final oldTag = p.ownerTag();
      await _tap(t, _key('oc2-copy-legacy'));
      for (final name in OculusV2.subs.take(2)) {
        await _tap(t, find.text(name));
      }
      await _tap(t, _key('oc2-first-1'));
      await _tap(t, _key('oc2-confirm'));
      expect(p.ownerTag(), isNot(oldTag));
      expect(s.oculusModData['forceDie'], 10);
      expect(s.oculusModData['extra'], isNull);
      expect(s.oculusModData['life'], 1);
      final old = s.schedePersonaggio[index];
      expect(old['sheetTag'], oldTag);
      expect(old['oculusModData']['extra']['elenco'], [1, 2]);
      expect(old['oculusModData']['rulesEdition'], isNull);
      p.load(jsonDecode(jsonEncode(old)));
      expect(s.oculusModData['forceDie'], 8);
      expect(s.activeGameMod, 'oculus');
      await closeFixture(t, p);
    },
  );
  testWidgets(
    'Master locale · selezione, difficoltà, revoca con catalogo aperto e nessun caricamento da Player',
    (t) async {
      final (s, p) = await _mount(t, master: true);
      final count = s.schedePersonaggio.length;
      await _tap(t, _key('oc2-new'));
      await _tap(t, _key('oc2-group-0'));
      final pg = oculusAdventureCharacters.first;
      await _tap(t, _key('oc2-difficulty-${pg['difficulty']}'));
      await _tap(t, _key('oc2-preset-${pg['id']}'));
      await _tap(t, _key('oc2-first-0'));
      final stale = t.widget<FilledButton>(_key('oc2-confirm')).onPressed!;
      s.updateOculumHomeUi(() {
        s.modalitaMaster = false;
      });
      stale();
      await _pump(t);
      await _pump(t);
      expect(_key('oc2-confirm'), findsNothing);
      expect(s.schedePersonaggio.length, count);
      s.updateOculumHomeUi(() {
        s.modalitaMaster = true;
        oculumStartupRole = OculumStartupRole.player;
      });
      await _pump(t);
      await _tap(t, _key('oc2-new'));
      expect(_key('oc2-group-0'), findsNothing);
      await closeFixture(t, p);
    },
  );
  testWidgets(
    'Master · seconda avventura, scheda precompilata, immunità, carcassa e tiro unico',
    (t) async {
      final (s, p) = await _mount(t, master: true);
      t.view.physicalSize = const Size(390, 844);
      await _pump(t);
      await _tap(t, _key('oc2-new'));
      await _tap(t, _key('oc2-group-1'));
      final pg = oculusAdventureCharacters.firstWhere(
        (e) => e['redImmune'] == true,
      );
      await _tap(t, _key('oc2-preset-${pg['id']}'));
      await _tap(t, _key('oc2-first-1'));
      await _tap(t, _key('oc2-confirm'));
      expect(s.oculusModData['name'], pg['name']);
      expect(s.oculusModData['life'], pg['hp']);
      expect(s.oculusModData['redImmune'], isTrue);
      expect(s.oculusModData['group'], isNull);
      expect(s.oculusModData['difficulty'], isNull);
      await _tap(t, _key('oc2-tab-2'));
      expect(
        find.textContaining('immune alla Corruzione Rossa'),
        findsOneWidget,
      );
      await _tap(t, _key('oc2-tab-3'));
      await _tap(t, _key('oc2-kill'));
      await _tap(t, find.text(oculusAdventureDrops.first['name']));
      final callback = t.widget<FilledButton>(_key('oc2-drop-0')).onPressed!;
      final old = s.oculusModData;
      callback();
      callback();
      await _pump(t);
      expect(old['kills'][0]['d6'], inInclusiveRange(1, 6));
      expect(old['kills'][0]['weapon'], isNull);
      expect(_key('oc2-drop-0'), findsNothing);
      expect((old['bag'] as Map).length, lessThanOrEqualTo(1));
      expect((old['bag'] as Map).values.every((n) => n == 1), isTrue);
      await closeFixture(t, p);
    },
  );
  testWidgets(
    'Stanza · richiede autentico Master. Sessione, coMaster, giocatore e ospite',
    (t) async {
      final (s, p) = await _mount(t, master: true);
      final auth = OculumAuthService.instance.stateNotifier;
      final saved = auth.value;
      addTearDown(() => auth.value = saved);
      final room = _Room('master');
      s.updateOculumHomeUi(() {
        s.realtimeService = room;
      });
      await _pump(t);
      await _tap(t, _key('oc2-new'));
      expect(_key('oc2-group-0'), findsNothing);
      await _tap(t, find.byTooltip('Chiudi').last);
      auth.value = const OculumAuthState(
        isAuthenticated: true,
        isGuest: false,
        isLoading: false,
        userId: 'account-local-test',
        provider: 'email',
      );
      s.updateOculumHomeUi(() {});
      await _pump(t);
      await _tap(t, _key('oc2-new'));
      expect(_key('oc2-group-0'), findsOneWidget);
      s.updateOculumHomeUi(() {
        room.authenticatedRole = 'coMaster';
      });
      await _pump(t);
      await _pump(t);
      expect(_key('oc2-group-0'), findsNothing);
      for (final role in ['coMaster', 'player', null]) {
        s.updateOculumHomeUi(() {
          room.authenticatedRole = role;
        });
        await _pump(t);
        await _tap(t, _key('oc2-new'));
        expect(_key('oc2-group-0'), findsNothing);
        await _tap(t, find.byTooltip('Chiudi').last);
      }
      room.authenticatedRole = 'master';
      s.updateOculumHomeUi(() {});
      await _pump(t);
      await _tap(t, _key('oc2-new'));
      expect(_key('oc2-group-0'), findsOneWidget);
      s.updateOculumHomeUi(() {
        s.realtimeService = _Room('master');
      });
      await _pump(t);
      await _pump(t);
      expect(_key('oc2-group-0'), findsNothing);
      await _tap(t, _key('oc2-new'));
      expect(_key('oc2-group-0'), findsOneWidget);
      final master = auth.value;
      auth.value = saved;
      auth.value = master;
      await _pump(t);
      await _pump(t);
      expect(_key('oc2-group-0'), findsNothing);
      s.realtimeService = null;
      await closeFixture(t, p);
    },
  );

  testWidgets(
    'Assegnazione Oculus II · nessuna fuga di privilegi dopo revoca o campagna A B A',
    (t) async {
      final (s, p) = await _mount(t, master: true);
      final auth = OculumAuthService.instance.stateNotifier;
      final saved = auth.value;
      addTearDown(() => auth.value = saved);
      final room = _Room('master');
      auth.value = const OculumAuthState(
        isAuthenticated: true,
        isGuest: false,
        isLoading: false,
        userId: 'account-local-test',
        provider: 'email',
      );
      void connect() {
        room.online = true;
        s.realtimeService = room;
        s.modalitaMaster = true;
        s.realtimeUsers = <Map<String, dynamic>>[
          {
            'userId': 'recipient-id',
            'role': 'player',
            'playerName': 'Recluta',
            'sheetAssignmentVersion': 1,
          },
        ];
      }

      s.updateOculumHomeUi(connect);
      await _pump(t);
      final tag = p.ownerTag();
      Future<void> open() async {
        unawaited(p.showAssignSheets());
        await _pump(t);
      }

      Future<VoidCallback> choose() async {
        await open();
        final check = _key('assign_sheet_$tag');
        expect(t.widget<CheckboxListTile>(check).value, isFalse);
        await _tap(t, _key('assignment_recipient'));
        await _tap(t, find.text('Recluta').last);
        await _tap(t, check);
        return t.widget<FilledButton>(_key('confirm_assign_sheets')).onPressed!;
      }

      final first = await choose();
      s.updateOculumHomeUi(() {
        room.authenticatedRole = 'player';
      });
      first();
      await _pump(t);
      await _pump(t);
      expect(room.sent, 0);
      expect(_key('assign_sheet_$tag'), findsNothing);
      room.authenticatedRole = null;
      s.updateOculumHomeUi(() {});
      await _pump(t);
      await open();
      expect(_key('assign_sheet_$tag'), findsNothing);
      await _tap(t, find.text('Chiudi').last);
      room.authenticatedRole = 'master';
      s.updateOculumHomeUi(() {});
      await _pump(t);
      final second = await choose();
      final a =
          jsonDecode(jsonEncode(p.campaignSnapshot())) as Map<String, dynamic>;
      s.updateOculumHomeUi(() {
        p.loadCampaign({...a, 'id': 'altro'});
        p.loadCampaign(a);
        connect();
      });
      second();
      await _pump(t);
      await _pump(t);
      expect(room.sent, 0);
      expect(_key('assign_sheet_$tag'), findsNothing);
      s.realtimeService = null;
      await closeFixture(t, p);
    },
  );
}
