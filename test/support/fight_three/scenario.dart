import 'dart:convert';
import 'dart:io';
import 'dart:math' show Random;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:oculum/main.dart';
import 'package:oculum/fight/settings.dart';
import 'package:oculum/fight/stage.dart';
import 'package:oculum/services/oculum_realtime_service.dart';
import 'package:oculum/services/oculum_auth_service.dart';

import '../../oculum_theme_effects_portrait_test.dart' show mountSheet;
import '../../oculum_october27_resources_test.dart' show closeFixture;

final attackMode = Platform.environment['OCULUM_MATRIX_ATTACK'] == '1';
final escapeMode = Platform.environment['OCULUM_MATRIX_ESCAPE'] == '1';
const bruma = 'BRUMOCU:3690BR01';
const cenere = 'CENEOCU:3690CE01';

class FixedDie implements Random {
  FixedDie(this.natural);
  final int natural;
  @override
  int nextInt(int max) => (natural - 1) % max;
  @override
  bool nextBool() => nextInt(2) == 1;
  @override
  double nextDouble() => nextInt(100) / 100;
}

typedef Json = Map<String, dynamic>;
const roles = ['master', 'alpha', 'beta'];
const tags = {
  'master': 'NEROOCU:3690MA01',
  'alpha': 'VELAOCU:3690AL01',
  'beta': 'NUBEOCU:3690BE01',
};
const names = {'master': 'Arbitro', 'alpha': 'Vela', 'beta': 'Nube'};
const teams = {'master': 'neutral', 'alpha': 'ally', 'beta': 'enemy'};
const colors = {
  'master': ('Iris', 0xffdba8ff),
  'alpha': ('Ghiaccio', 0xffb2ecff),
  'beta': ('Ambra', 0xffffe599),
};
const campaign = 'test-synthetic-003',
    encounter = 'encounter_1',
    instance = 'synthetic-01';
const renamed = 'Figli della Marea';
const channel = 'matrix_three';
final runDir = Platform.environment['OCULUM_MATRIX']!;
String _session(String who) => 'local-session-$who';
String _account(String who) => 'local-user-$who';
String _role(String who) => who == 'master' ? 'master' : 'player';
Json presence(String who) => {
  'userId': _account(who),
  'sessionId': _session(who),
  'role': _role(who),
  'activeSheetTag': tags[who],
  'localSheetTags': [tags[who]],
  'activeSheetName': names[who],
  'playerName': names[who],
  'campaignId': campaign,
  'protocolVersion': 4,
  'opposedRollReview': true,
};
Json roster(String who) => {
  'sheetTag': tags[who],
  'id': tags[who],
  'name': names[who],
  'side': who == 'beta' ? 'enemy' : (escapeMode ? 'ally' : 'party'),
  if (escapeMode && who == 'beta')
    'faunaPublic': {'wingCarryEligible': true, 'wingFlightWingsVisible': true},
  'fightTeamId': teams[who],
  'fightInstanceId': instance,
  'type': 'player',
  if (attackMode || escapeMode) 'nameRevealed': true,
  'actionUsed': false,
  'status': who == 'alpha' ? 'active' : 'ready',
  'reactionPoolInitialized': true,
  'reactionMax': 1,
  'reactionUsedRound': 1,
  'reactionPoolRound': 1,
  'reactionUsed': 0,
  'initialFastReactionExpired': true,
  'extraFastReactionCurrent': 1,
  'reactionFastUsed': 0,
};

Json npc(String tag, String name, String team) => {
  ...roster('beta')..remove('faunaPublic'),
  'id': tag,
  'sheetTag': tag,
  'name': name,
  'type': 'npc',
  'fightTeamId': team,
};

class Bus {
  Bus(this.who, this.tester);
  final String who;
  final WidgetTester tester;
  void log(String step, [Json? data]) {
    final row = {'role': who, 'pid': pid, 'step': step, ...?data};
    File('$runDir/$who.jsonl').writeAsStringSync(
      '${jsonEncode(row)}\n',
      mode: FileMode.append,
      flush: true,
    );
    debugPrint('TRI $who [$pid] $step ${data ?? ""}');
  }

  void put(String key, Json body) {
    final f = File('$runDir/$key.tmp');
    f.writeAsStringSync(jsonEncode(body), flush: true);
    f.renameSync('$runDir/$key.json');
  }

  Future<Json> get(String key) async {
    final path = File('$runDir/$key.json');
    if (!path.existsSync()) {
      final error = await tester.runAsync<String>(() async {
        final time = Stopwatch()..start();
        while (!path.existsSync()) {
          for (final p in roles) {
            if (File('$runDir/failure-$p.json').existsSync()) {
              return 'Peer $p aborted before $key';
            }
          }
          if (time.elapsed.inSeconds > 80) return 'Timeout $key';
          await Future<void>.delayed(const Duration(milliseconds: 65));
        }
        return '';
      });
      if (error != null && error.isNotEmpty) throw StateError(error);
    }
    return jsonDecode(path.readAsStringSync()) as Json;
  }

  Future<Map<String, Json>> barrier(String label, [Json? body]) async {
    put('$label-$who', {'role': who, 'pid': pid, ...?body});
    final rows = {for (final p in roles) p: await get('$label-$p')};
    expect(rows.values.map((r) => r['pid']).toSet(), hasLength(3));
    return rows;
  }
}

class LocalRoom extends OculumRealtimeService {
  LocalRoom(this.who, this.bus, OculumPerformanceProbe p)
    : super(
        roomId: channel,
        playerName: names[who]!,
        onEvent: p.receiveRealtime,
        onPresenceChanged: (_) {},
        onStatusChanged: (_) {},
      ) {
    authenticatedRole = _role(who);
  }
  final String who;
  final Bus bus;
  int revision = 0;
  final sent = <Json>[];
  @override
  bool get isConnected => true;
  @override
  String get roomSessionId => _session(who);
  @override
  String get authenticatedUserId => _account(who);
  Json packet(String event, Json payload) {
    final envelope = {
      ...payload,
      'sessionId': roomSessionId,
      'playerName': playerName,
      'authenticatedRole': authenticatedRole,
      'authenticatedUserId': authenticatedUserId,
      'senderRole': authenticatedRole,
      'senderTag': tags[who]!.toUpperCase(),
    };
    final packet = <String, dynamic>{'event': event, 'payload': envelope};
    final frozen = jsonDecode(jsonEncode(packet)) as Json;
    sent.add(frozen);
    bus.put('wire-$who-${sent.length.toString().padLeft(3, "0")}', frozen);
    return frozen;
  }

  @override
  Future<void> sendInitiativeSnapshot({
    required Json snapshot,
    required String campaignId,
    required String campaignName,
    required bool closed,
  }) async {
    if (who != 'master') throw StateError('Non-Master snapshot');
    packet('initiative_shared', {
      'snapshot': snapshot,
      'campaignId': campaignId,
      'campaignName': campaignName,
      'revision': ++revision,
      'serverSequence': revision,
      'closed': closed,
      'sentAt': DateTime.now().toUtc().toIso8601String(),
    });
  }

  @override
  Future<bool> sendCombatEvent(String event, Json payload) async {
    if (!OculumRealtimeService.supportedEvents.contains(event)) {
      throw ArgumentError(event);
    }
    packet(event, payload);
    return true;
  }

  Json get lastSnapshot =>
      sent.lastWhere((r) => r['event'] == 'initiative_shared');
  Iterable<Json> intents(String intent) => sent.where(
    (r) => r['event'] == 'combat_help' && r['payload']['intent'] == intent,
  );
  void receive(Json packet) {
    final copy = jsonDecode(jsonEncode(packet)) as Json;
    final body = copy['payload'] as Json;
    final origin = roles.singleWhere((p) => _session(p) == body['sessionId']);
    expect(body['authenticatedRole'], _role(origin));
    expect(body['authenticatedUserId'], _account(origin));
    expect(body['senderTag'], tags[origin]!.toUpperCase());
    onEvent(copy['event'] as String, oculumVerifiedPacketIdentity(body));
  }

  @override
  Future<void> sendPartyLog(String message) async {}
  @override
  Future<void> sendDiceRoll({
    required String label,
    required int roll,
    required int bonus,
    required int total,
  }) async {}
  @override
  Future<void> sendSharedSheet({
    required Json sheet,
    required String campaignId,
    required String campaignName,
    required String sheetId,
    required String sheetName,
    required String ownerTag,
    required String senderRole,
    required String targetAudience,
    required bool fromMaster,
    required bool masterParty,
    List<String> targetTags = const [],
    String deliveryId = '',
  }) async {}
  @override
  Future<bool> sendSharedSheetConfirmed({
    required Json sheet,
    required String campaignId,
    required String campaignName,
    required String sheetId,
    required String sheetName,
    required String ownerTag,
    required String senderRole,
    required String targetAudience,
    required bool fromMaster,
    required bool masterParty,
    List<String> targetTags = const [],
    List<String> allowClearFields = const [],
    String deliveryId = '',
  }) async => false;
}

// Launch only via scripts/oculum_fight_three.py, one process per role.
// Authentication and Presence are synthetic. Drive onEvent with immutable
// JSON copies to exercise the production UI and handlers across processes.
void scenario(String who) {
  TestWidgetsFlutterBinding.ensureInitialized();
  final bytes = ByteData.sublistView(
    img.encodePng(img.Image(width: 32, height: 32)),
  );
  final manifest = ByteData.sublistView(
    File('build/unit_test_assets/AssetManifest.bin').readAsBytesSync(),
  );
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', (ByteData? message) async {
          final name = utf8.decode(
            message!.buffer.asUint8List(
              message.offsetInBytes,
              message.lengthInBytes,
            ),
          );
          if (name.endsWith('.ttf')) {
            return ByteData.sublistView(
              File(
                Platform.environment['OCULUM_MATRIX_FONT'] ??
                    'assets/fonts/Poppins-Regular.ttf',
              ).readAsBytesSync(),
            );
          }
          if (name == "AssetManifest.bin") return manifest;
          if (name.startsWith('assets/') &&
              (name.endsWith('.png') ||
                  name.endsWith('.webp') ||
                  name.endsWith('.jpg'))) {
            return bytes;
          }
          return null;
        });
  });
  testWidgets('Client $who', (tester) async {
    final bus = Bus(who, tester);
    final master = who == 'master';
    final dynamic s = await mountSheet(tester, const Size(1440, 1000));
    final p = OculumPerformanceProbe(s);
    // Disk work on the temporary fixture is real. Drive it to completion
    // before installing the synthetic room and declaring the client ready.
    var loaded = false;
    p.initialSheetLoad().then((_) {
      loaded = true;
    });
    for (var i = 0; i < 160 && !loaded; i++) {
      await tester.pump(const Duration(milliseconds: 90));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    bus.log('startup', {'complete': loaded});
    expect(
      loaded,
      isTrue,
      reason: 'The synthetic sheet must finish loading before admission.',
    );
    p.cancelPendingSave();
    s.datiCaricati = false;
    s.masterInitiativeGroups.clear();
    s.masterInitiativeTokens.clear();
    s.selectedMasterInitiativeGroupId = encounter;
    p.ensureEncounters();

    final original = OculumAuthService.instance.stateNotifier.value;
    final service = LocalRoom(who, bus, p);
    final oldFx = fightSettings.fx, oldMusic = fightSettings.music;
    Future<void> frame([int ms = 0]) async {
      await tester.pump();
      if (ms > 0) await tester.pump(Duration(milliseconds: ms));
      await tester.pump();
    }

    Future<void> tap(Finder finder) async {
      expect(finder, findsWidgets);
      await Scrollable.ensureVisible(
        tester.element(finder.first),
        alignment: .5,
      );
      await frame(350);
      await tester.tap(finder.first);
      await frame(405);
      expect(tester.takeException(), isNull);
    }

    Finder key(String id) => find.byKey(ValueKey(id));
    EivaStage scene() => tester.widget<EivaStage>(find.byType(EivaStage));
    final g = s.masterInitiativeGroups.first as Json;
    Json view() => master ? g : s.realtimeVisibleInitiativeSnapshot as Json;
    var sentToPeers = 0;
    Future<void> sync(String phase) async {
      if (master) {
        bus.put('$phase-batch', {
          'events': service.sent.skip(sentToPeers).toList(),
        });
        sentToPeers = service.sent.length;
        bus.put(phase, service.lastSnapshot);
      } else {
        final packet = await bus.get(phase);
        final batch = await bus.get('$phase-batch');
        final revisionBefore = s.realtimeInitiativeRevision as int;
        for (final inbound in (batch['events'] as List).cast<Json>()) {
          // The Master's first escape notice reaches the observer but is
          // lost for the carrier. Snapshots still arrive at both players.
          if (phase == 'notice' &&
              who == 'beta' &&
              inbound['payload']['stage'] == 'notice') {
            continue;
          }
          service.receive(inbound);
          await frame(0);
        }
        await frame(350);
        expect(s.realtimeInitiativeRevision, greaterThan(revisionBefore));
        expect(tester.takeException(), isNull);
        expect(s.realtimeInitiativeRevision, packet['payload']['revision']);
        expect(view()['encounterId'], encounter);
      }
    }

    late String scope, ink;
    int personal() => fightSettings.look(scope).teams[ink]!.first.toARGB32();
    void checkInk() {
      expect(scene().inkScope, scope);
      expect(scene().teamInkKey!('enemy'), ink);
      expect(personal(), colors[who]!.$2);
      for (final r in service.sent) {
        final raw = jsonEncode(r);
        expect(raw.contains(scope), isFalse);
        expect(raw.contains(ink), isFalse);
      }
    }

    try {
      OculumAuthService.instance.stateNotifier.value = OculumAuthState(
        isAuthenticated: true,
        isGuest: false,
        isLoading: false,
        userId: _account(who),
        provider: 'email',
        isOffline: true,
      );
      expect(OculumRealtimeService.supabaseAvailable, false);
      s.datiCaricati = false;
      s.activeCampaignId = campaign;
      final sheet = p.snapshot()
        ..['id'] = tags[who]
        ..['sheetTag'] = tags[who]
        ..['nome'] = names[who]
        ..['planarRuntime'] = <String, dynamic>{};
      if (escapeMode && who == 'beta') {
        sheet['monsterBookSourceId'] = 'nuvi';
        sheet['planarRuntime']['wingFlight'] = {
          'airborne': true,
          'manifested': true,
          'encounterId': encounter,
        };
        final stats = sheet['hiddenEyeStats'] as List;
        final reflex = stats
            .whereType<Map>()
            .where((s) => s['id'] == 'riflessi')
            .firstOrNull;
        if (reflex == null) {
          stats.add({'id': 'riflessi', 'nome': 'Riflessi', 'valore': 50});
        } else {
          reflex['valore'] = 50;
        }
      }
      s.schedePersonaggio
        ..clear()
        ..add(sheet);
      s.schedaCorrente = 0;
      p.load(sheet);
      p.ensureSheetTags();
      expect(p.ownerTag(), tags[who]);
      s.modalitaMaster = master;
      s.sonoCoMaster = false;
      s.isMasterHost = master;
      s.realtimeService = service;
      s.realtimeUsers = roles.map(presence).toList();
      s.masterInitiativeTokens.clear();
      if (master) {
        s.masterInitiativeTokens.addAll(<Json>[
          roster('alpha'),
          roster('beta'),
          roster('master'),
          if (escapeMode) ...[
            npc(bruma, 'Bruma', 'enemy'),
            npc(cenere, 'Cenere', 'team:scorie'),
          ],
        ]);
        g.addAll(<String, dynamic>{
          'name': 'La marea',
          if (escapeMode)
            'fightTeams': [
              {'id': 'team:scorie', 'name': 'Scorie', 'colorArgb': 0xffef927a},
            ],
          'fightStarted': true,
          'fightInstanceId': instance,
          'combatEnded': false,
          'passRevision': 0,
        });
        s.masterInitiativeActiveIndex = 0;
        s.masterInitiativeRound = 1;
        s.masterInitiativePublished = true;
        p.recordCurrentEncounter();
      } else {
        g['fightStarted'] = false;
        p.recordCurrentEncounter();
      }
      fightSettings.fx = 0;
      fightSettings.music = 0;
      s.updateOculumHomeUi(() {
        s.paginaCorrente = 0;
        s.activeGameMod = '';
        s.temiOldSchool = false;
        s.nuovoDesignOculum = 'cattedrale';
        s.referenceSheetSection = 'general';
        s.datiCaricati = true;
        s.ispirazioniController.text = '0';
        s.superIspirazioniController.text = '0';
        s.ispirazioniOculumController.text = '0';
        s.fortuna = 0;
        s.fatePactUsed = true;
        s.proponiFortunaDopoTiro = false;
        s.slotMachineRollsEnabled = false;
      });
      await frame(250);
      expect(p.realtimeLocalRole, _role(who));
      bus.log('ready', {
        'tag': p.ownerTag(),
        'scope': p.permissionScope,
        'master': p.masterPermissions,
      });
      if (!master) expect(key('eiva_open_$encounter'), findsNothing);
      await bus.barrier('ready');
      if (master) {
        p.syncMasterTurnOrder();
        await frame(210);
      }
      await sync('intro');
      await tap(key('eiva_open_$encounter'));
      s.datiCaricati = false;
      if (who == 'alpha') tester.view.physicalSize = const Size(390, 844);
      if (who == 'beta') tester.view.physicalSize = const Size(768, 920);
      await frame(400);
      expect(find.byType(EivaStage), findsOneWidget);
      bus.log('opened', {
        'team': scene().viewerTeam,
        'active': scene().active,
        'teams': [for (final a in scene().actors) a.team],
      });
      expect(scene().active, tags['alpha']);
      // Only a token's owner determines orientation. Public masking applies
      // independently, both to the received data and to the visible label.
      expect(scene().viewerTeam, teams[who]);
      if (!master) {
        final expectedName = attackMode || escapeMode ? names['beta'] : '???';
        final publicNube = (view()['tokens'] as List)
            .whereType<Map>()
            .singleWhere((token) => token['id'] == tags['beta']);
        expect(publicNube['name'], expectedName);
        final projected = scene().actors.singleWhere(
          (a) => a.id == tags['beta'],
        );
        expect(projected.name, expectedName);
      }
      expect(scene().actors.map((a) => a.team).toSet(), {
        'ally',
        'enemy',
        'neutral',
        if (escapeMode) 'team:scorie',
      });
      expect(key('eiva_teams'), master ? findsOneWidget : findsNothing);
      expect(key('eiva_quick_toggle'), master ? findsOneWidget : findsNothing);
      expect(key('eiva_pass'), who == 'alpha' ? findsOneWidget : findsNothing);
      scope = scene().inkScope;
      ink = scene().teamInkKey!('enemy');
      final before = jsonEncode(view());
      final outs = service.sent.length;
      await tap(key('eiva_team_enemy'));
      await tap(key('ink_pair_${colors[who]!.$1}'));
      await tap(key('ink_apply'));
      checkInk();
      expect(
        jsonEncode(view()) == before,
        isTrue,
        reason: 'View mutation when setting local palette',
      );
      expect(service.sent.length, outs);
      final readBack = FightSettings();
      await readBack.load();
      expect(readBack.look(scope).teams[ink]!.first.toARGB32(), personal());
      bus.log('paint', {
        'pair': colors[who]!.$1,
        'argb': personal().toRadixString(16),
        'outbound': service.sent.length - outs,
      });
      final inks = await bus.barrier('paint', {
        'value': personal(),
        'scope': scope,
        'key': ink,
      });
      for (final k in ['scope', 'value', 'key']) {
        expect(inks.values.map((r) => r[k]).toSet(), hasLength(3));
      }
      if (master) {
        await tap(key('eiva_teams'));
        await tap(key('reference_fight_team_edit_enemy'));
        await tester.enterText(
          key('reference_fight_team_name'),
          '  Figli   della Marea  ',
        );
        await frame(250);
        await tap(find.widgetWithText(FilledButton, 'Salva'));
        await tap(find.widgetWithText(TextButton, 'Chiudi'));
        await tap(key('eiva_quick_toggle'));
        expect(
          service.lastSnapshot['payload']['snapshot']['quickMode']['remaining'],
          90,
        );
        for (final r in inks.values) {
          expect(jsonEncode(service.lastSnapshot).contains(r['key']), isFalse);
          expect(
            jsonEncode(service.lastSnapshot).contains(r['scope']),
            isFalse,
          );
        }
      }
      await sync('rename');
      checkInk();
      expect(
        scene().actors.singleWhere((a) => a.id == tags['beta']).teamName,
        renamed,
      );
      expect(key('eiva_quick_time'), findsOneWidget);
      String digits() => tester.widget<Text>(key('eiva_quick_time')).data!;
      bus.log('rename', {
        'team': renamed,
        'clock': digits(),
        'color': personal().toRadixString(16),
      });
      await bus.barrier('renamed');
      if (who == 'alpha') {
        await tap(key('eiva_pass'));
        await tap(find.widgetWithText(TextButton, 'Annulla'));
        expect(service.intents('pass'), isEmpty);
        await tap(key('eiva_pass'));
        await tap(key('eiva_pass_confirm'));
        final pass = service.intents('pass').single;
        expect(scene().active, tags['alpha']);
        expect(key('eiva_pass_guard'), findsNothing);
        bus.put('pass', pass);
        bus.log('pass', {
          'cancelPackets': 0,
          'confirmedPackets': 1,
          'stillOwnTurn': true,
        });
      }
      if (master) {
        final pass = await bus.get('pass');
        service.receive(pass);
        await frame(200);
        expect(s.masterInitiativeActiveIndex, 1);
        final count = service.revision;
        service.receive(pass);
        await frame(200);
        expect(s.masterInitiativeActiveIndex, 1);
        expect(service.revision, count);
        expect(g['passRevision'], 1);
        bus.log('replay', {
          'turn': s.masterInitiativeActiveIndex,
          'revision': g['passRevision'],
          'guard': s.masterInitiativeTokens.first['eivaPassGuard'],
        });
      }
      if (who == 'beta') {
        service.receive(await bus.get('pass'));
        await frame();
        expect(scene().active, tags['alpha']);
      }
      await sync('afterPass');
      if (!master) {
        service.receive(await bus.get('intro'));
        await frame(200);
        service.receive(await bus.get('afterPass'));
        await frame(200);
      }
      checkInk();
      expect(scene().active, tags['beta']);
      expect(view()['passRevision'], 1);
      expect(view()['tokens'][0]['eivaPassGuard'], '$instance:1:0');
      expect(
        key('eiva_pass_guard'),
        who == 'alpha' ? findsOneWidget : findsNothing,
      );
      expect(key('eiva_pass'), who == 'beta' ? findsOneWidget : findsNothing);
      bus.log('newTurn', {
        'turn': scene().active,
        'guard': key('eiva_pass_guard').evaluate().length,
        'clock': digits(),
        'pass': key('eiva_pass').evaluate().length,
      });
      await bus.barrier('phase1');
      if (attackMode || escapeMode) {
        void trace(String where) {
          if (!master) return;
          bus.log('state-$where', {
            'role': p.realtimeLocalRole,
            'service': identical(s.realtimeService, service),
            'count': s.realtimeUsers.length,
            'scope': p.permissionScope,
            'group': s.selectedMasterInitiativeGroupId,
            'pub': s.masterInitiativePublished,
            'idx': s.masterInitiativeActiveIndex,
            'revision': g['passRevision'],
            'guard': s.masterInitiativeTokens[0]['eivaPassGuard'],
            'reqs': s.onlineCombatRequests.length,
          });
        }

        trace('start');
        Future<void> waitFor(String stage, bool Function() condition) async {
          for (int i = 0; i < 15 && !condition(); i++) {
            await tester.runAsync(() async {
              await Future<void>.delayed(const Duration(milliseconds: 35));
            });
            await frame(130);
          }
          if (!condition()) {
            bus.log('blocked-$stage', {
              'events': service.sent.map((r) => r['event']).toList(),
              'controls': tester
                  .widgetList<Text>(find.byType(Text))
                  .map((t) => t.data)
                  .whereType<String>()
                  .map((s) => s.length > 70 ? s.substring(0, 70) : s)
                  .toList()
                  .reversed
                  .take(17)
                  .toList(),
            });
            throw StateError('Missing $stage');
          }
        }

        if (escapeMode) {
          // The quick pass above has moved the turn from Vela to Nube.
          // Flight spends Nube's action. Blocking it is an out-of-turn reaction.
          Iterable<Json> escape(String stage) => service.sent.where(
            (r) =>
                r['event'] == 'combat_scout' &&
                r['payload']['escapeEvent'] == true &&
                r['payload']['stage'] == stage,
          );
          Json token(String tag) => (view()['tokens'] as List)
              .cast<Json>()
              .singleWhere((t) => t['id'] == tag);
          Future<void> deliver(Json batch) async {
            for (final packet in (batch['events'] as List).cast<Json>()) {
              service.receive(packet);
              await frame();
            }
            await frame(350);
          }

          void checkTurn() {
            expect(view()['passRevision'], 2);
            expect(view()['activeIndex'], 2);
            expect(token(tags['master']!)['status'], 'active');
            expect(token(tags['master']!)['actionUsed'], false);
            expect(token(tags['beta']!)['actionUsed'], true);
          }

          void checkCosts() {
            checkTurn();
            expect(token(tags['alpha']!)['reactionUsed'], 1);
            expect(token(tags['alpha']!)['reactionFastUsed'], 0);
            expect(token(bruma)['actionUsed'], false);
          }

          void checkResult() {
            checkCosts();
            for (final tag in [tags['beta']!, bruma]) {
              expect(token(tag)['status'], 'fled');
              expect(token(tag)['outsideFight'], true);
            }
            expect(view()['combatEnded'], isNot(true));
            expect(find.text('Valuta fuga'), findsNothing);
            if (who == 'beta') {
              expect(p.currentHp(), 13);
              expect(s.currentVolontaController.text, '6');
              expect(s.currentOculumController.text, '2');
              expect(s.scudoController.text, '3');
              expect(find.byType(EivaStage, skipOffstage: false), findsNothing);
              expect(
                find.byType(BottomSheet, skipOffstage: false),
                findsNothing,
              );
              expect(s.currentScreenDiceOverlay, isNull);
              expect(s.paginaCorrente, 0);
              expect(s.referenceSheetSection, 'general');
              expect(s.temiOldSchool, false);
              expect(s.nuovoDesignOculum, 'cattedrale');
              expect(key('mobile-support'), findsOneWidget);
              expect(key('eiva_open_$encounter'), findsNothing);
            } else {
              checkInk();
              expect(scene().actors.map((a) => a.name), [
                'Vela',
                'Arbitro',
                'Cenere',
              ]);
              expect(scene().active, tags['master']);
              expect(key('eiva_quick_time'), findsOneWidget);
              expect(key('eiva_pass'), master ? findsOneWidget : findsNothing);
            }
          }

          p.setSheetRollRandom(
            natural: FixedDie(who == 'beta' ? 17 : 9),
            rescue: FixedDie(18),
          );
          final cursor = service.sent.length;
          if (who == 'beta') {
            s.updateOculumHomeUi(() {
              s.datiCaricati = true;
              s.modalitaDesktop = false;
              s.statThresholdReward = 'volonta:fixture';
              s.currentHpController.text = '13';
              s.currentVolontaController.text = '6';
              s.currentOculumController.text = '2';
              s.scudoController.text = '3';
            });
            await frame(320);
            expect(p.combatTurnResources()['actions'], 1);
            await tap(key('eiva_actions'));
            await tap(find.text('Fuga in volo con un compagno'));
            await tap(find.widgetWithText(SimpleDialogOption, 'Bruma'));
            await waitFor('escape-offer', () => escape('offer').isNotEmpty);
            final q = escape('offer').single['payload'];
            expect(q['passengerTag'], bruma);
            expect(q['natural'], 17);
            expect(p.combatTurnResources()['actions'], 0);
            expect(p.combatTurnResources()['reactions'], 1);
            bus.log('offer', {
              'total': q['total'],
              'cost': p.combatTurnResources(),
            });
            // Drop the original offer. A retry must reach the Master as an
            // offer with the same die and spend, never as an attack.
            final original = escape('offer').single;
            await p.retryCombat();
            await frame(550);
            expect(escape('offer'), hasLength(2));
            expect(escape('offer').last, original);
            expect(p.combatTurnResources()['actions'], 0);
            bus.put('offer-batch', {
              'events': [escape('offer').last],
            });
          }
          final offers = await bus.get('offer-batch');
          if (who != 'beta') {
            await deliver(offers);
          }
          if (master) {
            await waitFor('notice', () => escape('notice').isNotEmpty);
            final notice = escape('notice').single['payload'];
            expect(notice['flightPassengerAuthorized'], true);
            expect(notice['passengerTag'], bruma);
          }
          await sync('notice');
          await frame(610);
          checkTurn();
          if (who == 'beta') {
            final count = escape('offer').length;
            await p.retryCombat();
            await frame(250);
            expect(escape('offer').length, count + 1);
            // The first initiative snapshot can add the endpoint bindings.
            // No die, cost or identity from the offer may change.
            final retry = escape('offer').last['payload'] as Json;
            for (final entry
                in (escape('offer').first['payload'] as Json).entries) {
              expect(retry[entry.key], entry.value, reason: entry.key);
            }
            bus.put('retry-offer', {
              'events': [escape('offer').last],
            });
          }
          if (master) {
            final first = escape('notice').single['payload'];
            await deliver(await bus.get('retry-offer'));
            expect(escape('notice'), hasLength(2));
            final latest = escape('notice').last['payload'];
            for (final k in [
              'id',
              'sourceTag',
              'passengerTag',
              'natural',
              'total',
              'noticed',
              'noticeRevision',
            ]) {
              expect(latest[k], first[k], reason: k);
            }
            for (final k in [
              'answers',
              'flightResultDraft',
              'turnResourceSpends',
              'sourceName',
            ]) {
              expect(latest.containsKey(k), isFalse, reason: k);
            }
            bus.put('retry-notice', {
              'events': [escape('notice').last],
            });
          } else {
            await deliver(await bus.get('retry-notice'));
          }
          if (who == 'beta') {
            final count = escape('offer').length;
            await p.retryCombat();
            await frame(200);
            expect(escape('offer').length, count);
          }
          checkTurn();
          expect(scene().active, tags['master']);
          await bus.barrier('notice-seen');
          if (who != 'beta') {
            expect(find.text('Valuta fuga'), findsOneWidget);
            await tap(key('eiva_actions'));
            expect(find.text('Nube con Bruma'), findsOneWidget);
          }
          if (who == 'alpha') {
            expect(p.combatTurnResources()['reactions'], 1);
            await tap(find.text('Blocca · Azione/Reazione'));
            await frame(730);
            await waitFor('block', () => escape('answer').isNotEmpty);
            final answer = escape('answer').single['payload'];
            expect(answer['answer'], 'block');
            expect(p.combatTurnResources()['reactions'], 0);
            expect(p.combatTurnResources()['fast'], 1);
            bus.log('block', {
              'roll': answer['total'],
              'cost': p.combatTurnResources(),
            });
            if (key('eiva_panel_die').evaluate().isNotEmpty) {
              await tap(key('eiva_panel_die'));
            }
            await tester.binding.handlePopRoute();
            await frame(560);
            bus.put('responses', {
              'events': service.sent.skip(cursor).toList(),
            });
          }
          final responses = await bus.get('responses');
          if (who != 'alpha') {
            await deliver(responses);
            await deliver(responses);
          }
          if (master) {
            checkCosts();
            expect(find.textContaining('Vela · Blocco'), findsOneWidget);
            await tap(
              find.text('Concludi confronto · chi non risponde rinuncia'),
            );
            await waitFor('result', () => escape('result').isNotEmpty);
            expect(escape('result').single['payload']['success'], true);
          }
          await sync('out');
          await frame(1260);
          if (master && find.byType(BottomSheet).evaluate().isNotEmpty) {
            await tester.binding.handlePopRoute();
            await frame(550);
          }
          checkResult();
          if (who != 'beta') {
            final stale =
                (responses['events'] as List).cast<Json>().singleWhere(
                      (r) => r['payload']['stage'] == 'answer',
                    )['payload']
                    as Json;
            for (final stage in ['answer', 'return']) {
              final id = 'legacy-$stage-$who';
              final old = <String, dynamic>{
                ...stale,
                'id': id,
                'stage': stage,
                'targetTag': tags[who],
                if (stage == 'return') 'sourceTag': tags[who],
                'status': 'pending',
              };
              s.onlineCombatRequests[id] = old;
              s.notifyActiveSheetSummaryChanged();
              final previous = digits();
              await frame(2400);
              await p.retryCombat();
              await frame(500);
              bus.log('legacy-$stage', {
                'pass': key('eiva_pass').evaluate().length,
                'reply': find.text('Rispondi').evaluate().length,
                'clock': digits(),
                'previous': previous,
                'stillPending': old['status'],
              });
              expect(find.text('Rispondi'), findsNothing);
              expect(scene().reactionDue, isFalse);
              expect(digits(), isNot(previous));
              expect(old['status'], 'pending');
              checkResult();
              s.onlineCombatRequests.remove(id);
              s.notifyActiveSheetSummaryChanged();
              await frame(150);
            }
          }
          final before = p.combatTurnResources();
          final clock = who == 'beta' ? null : digits();
          // Replay the original messages *after* resolution too. A stale
          // dialog, resource debit or extra turn must never survive a retry.
          if (master) {
            await deliver(offers);
            await deliver(responses);
            expect(escape('notice'), hasLength(2));
            expect(escape('result'), hasLength(1));
          } else {
            await deliver(await bus.get('out-batch'));
          }
          await p.retryCombat();
          await frame(1200);
          expect(
            service.sent.where(
              (r) =>
                  r['event'] == 'combat_attack' ||
                  r['event'] == 'combat_defense',
            ),
            isEmpty,
          );
          checkResult();
          expect(p.combatTurnResources(), before);
          if (clock != null) expect(digits(), isNot(clock));
          if (who == 'beta') {
            await tap(key('mobile-support'));
            expect(find.text('Rientra con Velo · Azione'), findsOneWidget);
            expect(find.text('Rientra con Riflessi · Azione'), findsOneWidget);
            await tester.binding.handlePopRoute();
            await frame(480);
            checkResult();
          }
          bus.log('afterEscape', {
            'turn': view()['tokens'][view()['activeIndex']]['id'],
            'rev': view()['passRevision'],
            'sheet': key('mobile-support').evaluate().isNotEmpty,
            'color': personal().toRadixString(16),
            'remaining': p.combatTurnResources(),
            'hp': p.currentHp(),
            if (clock != null) 'clock': digits(),
          });
          await bus.barrier('doneEscape');
          expect(tester.takeException(), isNull);
          return;
        }

        Iterable<Json> stage(String phase) => service.sent.where(
          (r) =>
              r['event'] == 'combat_scout' &&
              r['payload']['opposedRollReviewStage'] == phase,
        );
        Iterable<Json> events(String event) =>
            service.sent.where((r) => r['event'] == event);
        p.setSheetRollRandom(
          natural: FixedDie(who == 'alpha' ? 16 : 14),
          rescue: FixedDie(18),
        );
        if (who == 'beta') {
          expect(p.combatTurnResources()['actions'], 1);
          await tap(key('eiva_participants'));
          await tap(key('eiva_participant_${tags['alpha']}'));
          await tap(find.text('Attacca'));
          await waitFor(
            'Dichiara e tira',
            () => find.text('Dichiara e tira').evaluate().isNotEmpty,
          );
          await tap(find.text('Dichiara e tira'));
          await waitFor('proposal', () => stage('proposal').isNotEmpty);
          final proposal = stage('proposal').first;
          expect(proposal['payload']['targetTag'], tags['alpha']);
          bus.put('proposal', proposal);
          bus.log('declaration', {
            'target': proposal['payload']['targetTag'],
            'source': proposal['payload']['sourceTag'],
            'value': proposal['payload']['attack'],
          });
        }
        final proposal = await bus.get('proposal');
        final rid = proposal['payload']['id'];
        if (who != 'beta') {
          trace('beforeProposal');
          service.receive(proposal);
          trace('proposal');
          await frame(320);
        }
        if (who == 'alpha') {
          final cm = p.defenseCm();
          s.coreMasteryPoints['cm'] =
              (s.coreMasteryPoints['cm'] ?? 0) + 20 - cm;
          expect(p.defenseCm(), 20);
          await waitFor(
            'Rispondi',
            () => find.text('Rispondi').evaluate().isNotEmpty,
          );
          await tap(find.text('Rispondi'));
          await tap(find.widgetWithText(OutlinedButton, 'CM'));
          await waitFor('defense', () => stage('defense').isNotEmpty);
          final draft = s.onlineCombatRequests[rid] as Json;
          expect(draft['opposedRollDefenseNatural'], 16);
          expect(draft['opposedRollDefenseBase'], 41);
          expect(service.intents('guard'), isEmpty);
          expect(p.defenseCm(), 20);
          final reply = stage('defense').first;
          bus.log('parryDraft', {
            'cm': 20,
            'die': draft['opposedRollDefenseNatural'],
            'total': draft['opposedRollDefenseBase'],
            'spentBeforeHit': service.intents('guard').length,
          });
          bus.put('defenseReply', reply);
        }
        final reply = await bus.get('defenseReply');
        if (who != 'alpha') {
          service.receive(reply);
          trace('reply');
          await frame(300);
        }
        if (who == 'beta') {
          await waitFor('attack', () => events('combat_attack').isNotEmpty);
          final packet = events('combat_attack').first;
          expect(packet['payload']['opposedRollFinal'], true);
          expect(packet['payload']['id'], rid);
          bus.log('attack', {
            'roll': packet['payload']['natural'],
            'attack': packet['payload']['attack'],
            'resources': packet['payload']['turnResourceSpends']?.length,
            'left': p.combatTurnResources()['actions'],
          });
          bus.put('attack', packet);
          expect(p.combatTurnResources()['actions'], 0);
        }
        final packet = await bus.get('attack');
        if (who != 'beta') {
          trace('preAttack');
          service.receive(packet);
          trace('attack');
          await frame(250);
          trace('preAttack');
          service.receive(packet);
          trace('attack');
          await frame(250);
        }
        if (who == 'alpha') {
          await waitFor('guard', () => service.intents('guard').isNotEmpty);
          await waitFor(
            'defense-final',
            () => events('combat_defense').isNotEmpty,
          );
          final receipt = service.intents('guard').single;
          expect(receipt['payload']['guard'], '$instance:1:0');
          expect(p.defenseCm(), 20);
          bus.put('guard', receipt);
          bus.put('resolution', {
            'events': [
              for (final e in service.sent)
                if (const {'combat_defense', 'combat_ack'}.contains(e['event']))
                  e,
            ],
          });
          bus.log('parryFinal', {
            'receipts': service.intents('guard').length,
            'originalCM': p.defenseCm(),
            'spent': receipt['payload']['guard'],
            'result': s.onlineCombatRequests[rid]?['status'],
          });
        }
        final guard = await bus.get('guard');
        final resolved = await bus.get('resolution');
        if (who != 'alpha') {
          trace('preGuard');
          service.receive(guard);
          trace('guard');
          await frame(150);
          trace('preGuard');
          service.receive(guard);
          trace('guard');
          await frame(150);
          for (final reply in (resolved['events'] as List).cast<Json>()) {
            service.receive(reply);
            await frame(80);
          }
        }
        if (who == 'beta') {
          expect(p.combatTurnResources()['actions'], 0);
          bus.put('beta-acks', {'events': events('combat_ack').toList()});
        } else {
          final acks = await bus.get('beta-acks');
          for (final ack in (acks['events'] as List).cast<Json>()) {
            service.receive(ack);
            await frame(80);
          }
        }
        if (master) {
          bus.log('attackMaster', {
            'active': s.masterInitiativeActiveIndex,
            'rev': g['passRevision'],
            'guard': s.masterInitiativeTokens[0]['eivaPassGuard'],
            'action': s.masterInitiativeTokens[1]['actionUsed'],
          });
          expect(s.masterInitiativeTokens[0]['eivaPassGuard'], isNull);
          expect(s.masterInitiativeActiveIndex, 2);
          expect(g['passRevision'], 2);
        }
        await sync('postAttack');
        // A snapshot emitted before the Master saw our guard may still
        // carry its marker. Replays use the same marker until acknowledged.
        if (who == 'alpha') {
          final receipts = service.intents('guard').toList();
          expect(receipts, isNotEmpty);
          expect(receipts.length, lessThanOrEqualTo(6));
          expect(receipts.map((r) => r['payload']['guard']).toSet(), {
            '$instance:1:0',
          });
          bus.put('retries', {'events': receipts.skip(1).toList()});
        }
        final retries = await bus.get('retries');
        if (who != 'alpha') {
          final before = service.revision;
          for (final e in (retries['events'] as List).cast<Json>()) {
            service.receive(e);
            await frame(50);
          }
          if (master) {
            expect(service.revision, before);
            expect(s.masterInitiativeActiveIndex, 2);
            expect(g['passRevision'], 2);
            expect(s.masterInitiativeTokens[0]['eivaPassGuard'], isNull);
            bus.log('receipts', {
              'retried': retries['events'].length,
              'charged': 1,
            });
          }
        }
        checkInk();
        expect(view()['tokens'][0]['eivaPassGuard'], isNull);
        expect(view()['tokens'][1]['eivaPassGuard'], isNull);
        expect(scene().active, tags['master']);
        expect(key('eiva_pass_guard'), findsNothing);
        bus.log('afterAttack', {
          'turn': scene().active,
          'color': personal().toRadixString(16),
          'rev': view()['passRevision'],
        });
        await bus.barrier('doneAttack');
        expect(tester.takeException(), isNull);
        return;
      }

      if (!master) {
        await frame(94000);
        expect(digits(), '0:00');
        expect(scene().active, tags['beta']);
        expect(
          service.intents('pass'),
          who == 'alpha' ? hasLength(1) : isEmpty,
        );
      }
      await bus.barrier('timer-check');
      if (master) {
        await frame(89000);
        expect(s.masterInitiativeActiveIndex, 1);
        expect(digits(), '0:01');
        await frame(1000);
        expect(s.masterInitiativeActiveIndex, 2);
      }
      await sync('expired');
      checkInk();
      expect(scene().active, tags['master']);
      expect(view()['passRevision'], 2);
      expect(view()['tokens'][1]['eivaPassGuard'], '$instance:1:1');
      bus.log('expiry', {
        'active': scene().active,
        'clock': digits(),
        'revision': view()['passRevision'],
        'color': personal().toRadixString(16),
      });
      await bus.barrier('done');
      expect(tester.takeException(), isNull);
    } catch (error) {
      bus.put('failure-$who', {
        'role': who,
        'failure': error.toString().split('\n').first,
      });
      rethrow;
    } finally {
      fightSettings.fx = oldFx;
      fightSettings.music = oldMusic;
      s.realtimeService = null;
      s.datiCaricati = false;
      await closeFixture(tester, p);
      OculumAuthService.instance.stateNotifier.value = original;
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
