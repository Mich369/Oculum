import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/catalog/monsters/monster_book.dart';
import 'package:oculum/widgets/oculum_attack_planner.dart';
import 'oculum_eiva_integration_test.dart' show openEivaForTest;
import 'oculum_october27_resources_test.dart' show closeFixture;

void _art(WidgetTester tester) {
  final bytes = ByteData.sublistView(
    img.encodePng(img.Image(width: 8, height: 8)),
  );
  tester.binding.defaultBinaryMessenger.setMockMessageHandler(
    'flutter/assets',
    (message) async {
      final name = utf8.decode(
        message!.buffer.asUint8List(
          message.offsetInBytes,
          message.lengthInBytes,
        ),
      );
      if (name == 'AssetManifest.bin') {
        return const StandardMessageCodec().encodeMessage(<String, dynamic>{});
      }
      if (const ['.png', '.webp', '.jpg'].any(name.endsWith)) return bytes;
      return null;
    },
  );
}

Future<void> _pump(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 415));
  await tester.pump();
}

Future<void> _tap(WidgetTester t, Finder f) async {
  expect(f, findsOneWidget);
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _pump(t);
}

Finder _key(String key) => find.byKey(ValueKey(key));

typedef _Setup = ({
  dynamic state,
  OculumPerformanceProbe probe,
  CharacterArt art,
  Map<String, dynamic> group,
  String owner,
  String encounter,
});

Future<_Setup> _setup(
  WidgetTester t, {
  bool tricked = true,
  bool guest = true,
}) async {
  _art(t);
  final (s, raw, owner, encounter, group, _, shared) = await openEivaForTest(
    t,
    guest,
    campaignId: 'test-grimoire',
  );
  final p = raw as OculumPerformanceProbe;
  final visible = guest ? shared : group;
  final tokens = visible['tokens'] as List;
  final hero = tokens.first as Map;
  hero.addAll(<String, dynamic>{
    'reactionPoolRound': 2,
    'reactionPoolInitialized': true,
    'reactionNormalFirstRoundLocked': false,
    'reactionUsed': 0,
    'reactionUsedRound': 2,
    'reactionMax': 1,
    'reactionFastMax': 1,
    'actionUsed': false,
    'actionTurnRound': 2,
  });
  (tokens[1] as Map)
    ..remove('monsterBookId')
    ..['name'] = 'Avversario';
  tokens[2]['side'] = 'enemy';
  tokens[2]['name'] = 'Secondo';
  tokens[3]['fightTeamId'] = 'team:blue';
  visible['activeIndex'] = 0;
  visible['round'] = 2;
  final book = oculumRiteGrimoire(tricked: tricked);
  s.updateOculumHomeUi(() {
    s.datiCaricati = false;
    s.arti
      ..clear()
      ..add(book);
    s.skills.clear();
    s.inventario.clear();
    s.activeStructuredEffects.clear();
    s.statThresholdReward = '';
    s.volontaController.text = s.currentVolontaController.text = '12';
    s.oculumController.text = s.currentOculumController.text = '12';
    s.livelloController.text = '8';
    s.proponiFortunaDopoTiro = false;
    s.slotMachineRollsEnabled = false;
    s.realtimeUsers = <Map<String, dynamic>>[
      {'sessionId': 'foe', 'role': 'player', 'activeSheetTag': 'ENEMY'},
      {'sessionId': 'companion', 'role': 'player', 'activeSheetTag': 'PARTNER'},
    ];
    s.datiCaricati = true;
  });
  p.invalidateDerivedCaches();
  s.notifyActiveSheetSummaryChanged();
  await _pump(t);
  return (
    state: s,
    probe: p,
    art: book,
    group: visible,
    owner: owner,
    encounter: encounter,
  );
}

Future<void> _close(WidgetTester t, _Setup view) async {
  view.state.realtimeService = null;
  await closeFixture(t, view.probe);
}

Map<String, dynamic> _incoming(
  _Setup v,
  String id, {
  String? target,
  String name = 'Le sette vele',
  int slot = 0,
  int form = 1,
}) {
  final art = oculumRiteArtByName(name)!;
  final skill = art.skills[slot];
  final roman = const ['I', 'II', 'III'][form - 1];
  return <String, dynamic>{
    'id': id,
    'scope': v.probe.permissionScope,
    'campaignId': v.state.activeCampaignId,
    'encounterId': v.encounter,
    'sourceFightInstance': 'active-1',
    'targetFightInstance': 'active-1',
    'sessionId': 'foe',
    'senderRole': 'player',
    'senderTag': 'ENEMY',
    'sourceTag': 'ENEMY',
    'sourceName': 'private-alias',
    'targetTag': target ?? v.owner,
    'abilityName': '${art.nome} / ${skill.nome} $roman',
    'effects': [
      for (final e in skill.effettiEvoluzione(form))
        {
          ...e.toJson(),
          'valueExpression': '999999',
          'narrativeText': 'private-note',
        },
    ],
    'choice': 'vc',
    'attack': 18,
    'damage': 24,
  };
}

Future<void> _open(
  WidgetTester t,
  _Setup v, {
  String role = 'support',
  String? target,
}) async {
  if (target == null) {
    await _tap(t, _key('eiva_actions'));
  } else {
    await _tap(t, _key('eiva_participants'));
    await _tap(t, _key('eiva_participant_$target'));
    await _pump(t);
  }
  await _tap(t, _key('eiva_role_$role'));
  await _pump(t);
  await t.enterText(_key('combat-command-search'), 'Grimorio');
  await _pump(t);
  await _tap(
    t,
    find.text('${v.art.nome} · ${v.art.riteGrimoire!.filled}/6').first,
  );
  await _pump(t);
  expect(_key('grimoire-use-0'), findsOneWidget);
}

void main() {
  test('old custom Art unchanged and no invented slots from a legacy name', () {
    final prior = CharacterArt(
      nome: 'Grimorio',
      tipo: 'Arte',
      descrizione: 'Storico',
      skills: [ArtSkill(nome: 'Antica', evo1: '1', evo4: '4', evo5: '5')],
    );
    final saved = prior.toJson();
    expect(saved.containsKey('riteGrimoire'), false);
    final restored = CharacterArt.fromJson(saved);
    expect(restored.riteGrimoire, isNull);
    expect(restored.skills.single.evo5, '5');
    expect(restored.toJson(), saved);
    final plain = oculumRiteGrimoire();
    final trick = oculumRiteGrimoire(tricked: true);
    expect(plain.riteGrimoire!.ownCapacity, 6);
    expect(trick.riteGrimoire!.ownCapacity, 3);
    expect(trick.skills, isEmpty);
    expect((trick.riteGrimoire!.toJson()['pages'] as List), hasLength(6));
    expect(CharacterArt.fromJson(trick.toJson()).riteGrimoire!.tricked, isTrue);
  });

  test('unknown, duplicate, swapped and seventh pages are not executable', () {
    const valid = {'technique': 'Le sette vele / Virata a forbice I'};
    final book = OculumRiteGrimoire.fromJson({
      'type': 'tricked',
      'pages': [
        valid,
        null,
        null,
        valid,
        {...valid, 'technique': 'Le sette vele / Virata a forbice II'},
        {
          'technique': 'PG / Inventata',
          'effects': [1],
        },
        valid,
      ],
    })!;
    expect(book.filled, 1);
    expect(
      (book.toJson()['pages'] as List)[3],
      containsPair('technique', valid['technique']),
    );
    expect(
      OculumRiteGrimoire.fromJson({
        'type': 'normal',
        'pages': [valid],
      })!.filled,
      0,
    );
    expect(OculumRiteGrimoire.fromJson({'type': 'unknown'}), isNull);
  });

  testWidgets(
    'Eiva owner edits a six-page grimoire and keeps a live original',
    (t) async {
      final v = await _setup(t, tricked: false, guest: false);
      final source = oculumRiteArtByName('Le sette vele')!;
      v.state.arti.add(source);
      v.state.arti.add(oculumStarterElementArt('fuoco'));
      v.state.arti.add(
        CharacterArt(
          nome: 'Nascosta',
          tipo: 'Art',
          descrizione: '',
          skills: [
            ArtSkill(
              nome: 'Mai passiva',
              evo1: 'passiva',
              tipiPerLivello: ['Passiva'],
            ),
          ],
        ),
      );
      await _open(t, v);
      for (var i = 0; i < 6; i++) {
        await _tap(t, _key('grimoire-use-$i'));
        expect(find.text('Mai passiva'), findsNothing);
        expect(find.byType(SimpleDialogOption), findsNWidgets(7 - i));
        await _tap(t, _key('grimoire-choice-0'));
      }
      final book = v.art.riteGrimoire!;
      expect(book.filled, 6);
      expect(CharacterArt.fromJson(v.art.toJson()).riteGrimoire!.filled, 6);
      expect(v.art.skills, isEmpty);
      expect(jsonEncode(book.toJson()), isNot(contains('Virata a forbice')));
      await _tap(t, _key('grimoire-edit-2'));
      await _tap(t, _key('grimoire-clear'));
      expect(book.filled, 5);
      expect(t.takeException(), isNull);
      await _close(t, v);
    },
  );

  testWidgets(
    'Incoming attack can be copied before defense using only catalogue data',
    (t) async {
      final v = await _setup(t);
      final packet = _incoming(v, 'public-1');
      v.probe.receiveCombat('combat_attack', packet);
      v.probe.receiveCombat('combat_attack', packet);
      expect(v.state.onlineCombatRequests, hasLength(1));
      expect(v.state.onlineCombatRequests['public-1']['status'], 'pending');
      await _pump(t);
      await _open(t, v);
      await _tap(t, _key('grimoire-use-3'));
      expect(find.text('Virata a forbice · I'), findsOneWidget);
      await _tap(t, _key('grimoire-choice-0'));
      final book = v.art.riteGrimoire!;
      expect(book.filled, 1);
      final json = jsonEncode(book.toJson());
      for (final value in [
        'private-alias',
        'private-note',
        '999999',
        'sourceTag',
        'targetTag',
        'effects',
      ]) {
        expect(json, isNot(contains(value)));
      }
      await _tap(t, _key('grimoire-use-4'));
      expect(find.text('Virata a forbice · I'), findsNothing);
      expect(t.takeException(), isNull);
      await _close(t, v);
    },
  );
  testWidgets('Unseen skills and replay after reveal never authorize a page', (
    t,
  ) async {
    final v = await _setup(t);
    final tokens = v.group['tokens'] as List;
    void receive(Map<String, dynamic> incoming) =>
        v.probe.receiveCombat('combat_attack', incoming);
    final first = _incoming(v, 'secret');
    tokens[1]['hidden'] = true;
    receive(first);
    tokens[1]['hidden'] = false;
    receive(first);
    tokens[1]['name'] = '???';
    receive(_incoming(v, 'anonymous'));
    tokens[1]['name'] = 'Avversario';
    tokens[1]['forgottenByBalena'] = true;
    receive(_incoming(v, 'forgotten'));
    tokens[1]['forgottenByBalena'] = false;
    receive({..._incoming(v, 'private'), 'sourceInvisibility': true});
    receive({..._incoming(v, 'transparent'), 'sourceTransparency': true});
    receive({..._incoming(v, 'draft'), 'opposedRollDraft': true});
    receive({..._incoming(v, 'forged'), 'sessionId': 'unregistered'});
    receive({
      ..._incoming(v, 'companion'),
      'senderTag': 'PARTNER',
      'sourceTag': 'PARTNER',
      'sessionId': 'companion',
    });
    receive({
      ..._incoming(v, 'not-form'),
      'abilityName': 'Le sette vele / ???',
    });
    receive({
      ..._incoming(v, 'bad-effect'),
      'effects': [
        {'id': 'other', 'type': 'danno'},
      ],
    });
    receive(_incoming(v, 'ward', slot: 1));
    expect(v.state.onlineCombatRequests['forged'], isNull);
    await _pump(t);
    await _open(t, v);
    await _tap(t, _key('grimoire-use-3'));
    expect(find.textContaining('Nessuna nuova forma'), findsOneWidget);
    expect(_key('grimoire-choice-0'), findsNothing);
    await _tap(t, find.text('Annulla'));
    expect(v.art.riteGrimoire!.filled, 0);
    expect(t.takeException(), isNull);
    await _close(t, v);
  });

  testWidgets(
    'A known Skill cannot acquire a second cooldown as an enemy copy',
    (t) async {
      final v = await _setup(t);
      v.state.arti.add(oculumRiteArtByName('Le sette vele')!);
      v.probe.invalidateDerivedCaches();
      v.probe.receiveCombat(
        'combat_attack',
        _incoming(v, 'mirror', target: 'PARTNER'),
      );
      await _pump(t);
      await _open(t, v);
      await _tap(t, _key('grimoire-use-3'));
      expect(find.textContaining('Nessuna nuova forma'), findsOneWidget);
      expect(_key('grimoire-choice-0'), findsNothing);
      expect(t.takeException(), isNull);
      await _close(t, v);
    },
  );

  testWidgets(
    'The three most recent distinct opposing skills are offered in order',
    (t) async {
      final v = await _setup(t);
      for (final (i, name) in [
        'Cava del tuono',
        'Monoliti erranti',
        'Le sette vele',
        'Nidi di brace',
        'Le sette vele',
      ].indexed) {
        v.probe.receiveCombat(
          'combat_attack',
          _incoming(
            v,
            'seen-$i',
            name: name,
            form: i == 4 ? 2 : 1,
            target: 'PARTNER',
          ),
        );
      }
      await _pump(t);
      await _open(t, v);
      await _tap(t, _key('grimoire-use-3'));
      expect(find.textContaining('Gradino mancante'), findsNothing);
      for (final (i, name) in [
        'Virata a forbice · II',
        'Braci a ventaglio · I',
        'Pietre gemelle · I',
      ].indexed) {
        expect(
          find.descendant(
            of: _key('grimoire-choice-$i'),
            matching: find.text(name),
          ),
          findsOneWidget,
        );
      }
      expect(_key('grimoire-choice-3'), findsNothing);
      v.group['fightInstanceId'] = 'changed-encounter';
      await _tap(t, _key('grimoire-choice-0'));
      expect(v.art.riteGrimoire!.filled, 0);
      expect(t.takeException(), isNull);
      await _close(t, v);
    },
  );

  testWidgets(
    'The grimoire can learn a visible catalogue monster bite, no private aliases',
    (t) async {
      final v = await _setup(t);
      final source = monsterBookEntryById('opalus')!;
      final bite = oculumMonsterBookSkills(
        source,
      ).firstWhere((s) => s.nome.startsWith('Morso di cobalto'));
      final form = bite.forme.first;
      final label = '${bite.nome} / ${form.nome}';
      (v.group['tokens'] as List)[1]['monsterBookId'] = 'opalus';
      void bitePacket(String id) => v.probe.receiveCombat('combat_attack', {
        ..._incoming(v, id),
        'abilityName': label,
        'riteAttackEffect': form.effettiStrutturati.single.id,
        'effects': <Map<String, dynamic>>[],
      });
      expect(v.probe.partyKnowsMonsterName('opalus'), isFalse);
      bitePacket('unknown-bite');
      v.state.monsterBookPartyDiscoveries['${v.probe.permissionCampaignId}:opalus'] =
          <String, dynamic>{'nameKnown': true, 'seen': true};
      expect(v.probe.partyKnowsMonsterName('opalus'), isTrue);
      bitePacket('unknown-bite');
      await _pump(t);
      await _open(t, v);
      await _tap(t, _key('grimoire-use-3'));
      expect(find.textContaining('Nessuna nuova forma'), findsOneWidget);
      await _tap(t, find.text('Annulla'));
      bitePacket('opal-bite');
      await _pump(t);
      await _tap(t, _key('grimoire-use-3'));
      expect(find.text('${bite.nome} · I'), findsOneWidget);
      await _tap(t, _key('grimoire-choice-0'));
      final book = CharacterArt.fromJson(v.art.toJson()).riteGrimoire!;
      expect(book.filled, 1);
      final data = (book.toJson()['pages'] as List)[3];
      expect(data['technique'], label);
      expect(data['catalogue'], 'opalus');
      expect(jsonEncode(data), isNot(contains('private-alias')));
      expect(t.takeException(), isNull);
      await _close(t, v);
    },
  );

  for (final borrowed in [true, false]) {
    testWidgets(
      'Personal page invokes its original Skill · incorporated $borrowed',
      (t) async {
        final v = await _setup(t, tricked: false);
        final source = oculumRiteArtByName('Le sette vele')!;
        source.incorporata = borrowed;
        source.integritaCorrente = 30;
        final original = source.skills.first;
        final before = v.probe.availableArtResource('oculum');
        final price = original.oculumMinimoPerLivello(1);
        v.state.arti.add(source);
        v.probe.invalidateDerivedCaches();
        v.state.notifyActiveSheetSummaryChanged();
        await _pump(t);
        await _open(t, v);
        await _tap(t, _key('grimoire-use-0'));
        await _tap(t, _key('grimoire-choice-0'));
        await _tap(t, find.text('Chiudi'));
        await _open(t, v, role: 'attack', target: 'OTHER');
        await _tap(t, _key('grimoire-use-0'));
        await _tap(t, find.textContaining('I · $price/$price oculum'));
        await _tap(t, find.text('Attiva e spendi'));
        final dialog = find.byType(OculumAttackPlanner);
        expect(dialog, findsOneWidget);
        expect(t.widget<OculumAttackPlanner>(dialog).initialTarget, 'OTHER');
        await _tap(t, find.text('Dichiara e tira'));
        final sent = (v.state.onlineCombatRequests as Map).values
            .whereType<Map>()
            .where((req) => req['sourceTag'] == v.owner);
        for (var i = 0; i < 20 && sent.isEmpty; i++) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await _pump(t);
        }
        expect(sent, hasLength(1), reason: '${v.state.logEventi}');
        expect(sent.single['targetTag'], 'OTHER');
        expect(
          sent.single['abilityName'],
          'Le sette vele / Virata a forbice I',
        );
        expect(v.probe.availableArtResource('oculum'), before - price);
        expect(
          original.cooldownPerLivello[0].remaining,
          original.cooldownPerLivello[0].amount,
        );
        expect((v.group['tokens'] as List).first['actionUsed'], isTrue);
        expect(source.integritaCorrente, lessThan(30));
        expect(source.incorporata, borrowed);
        expect(source.openAttiva, isFalse);
        expect(original.livello, borrowed ? 0 : 1);
        expect(original.activeTurnsRemaining, borrowed ? 0 : 6);
        expect(v.art.skills, isEmpty);
        expect(t.takeException(), isNull);
        await _close(t, v);
      },
    );
  }
  for (final result in [
    'cancel',
    'changed target',
    'changed team',
    'attack',
    'reaction',
  ]) {
    testWidgets(
      'Grimorio truccato · $result pairs one cost with the real declaration',
      (t) async {
        final v = await _setup(t);
        final packet = _incoming(v, 'seen-1', target: 'PARTNER');
        v.probe.receiveCombat('combat_attack', packet);
        expect(v.state.onlineCombatRequests, hasLength(1));
        if (result == 'reaction') v.group['activeIndex'] = 1;
        final hero = (v.group['tokens'] as List).first as Map;
        final before = v.probe.availableArtResource('oculum');
        final original = oculumRiteArtByName('Le sette vele')!.skills.first;
        final price = original.oculumMinimoPerLivello(1);
        await _pump(t);
        await _open(t, v, role: 'attack', target: 'OTHER');
        await _tap(t, _key('grimoire-use-3'));
        await _tap(t, _key('grimoire-choice-0'));
        await _tap(t, _key('grimoire-use-3'));
        await _tap(t, find.text('Conferma'));
        await _pump(t);
        final dialog = find.byType(OculumAttackPlanner);
        expect(dialog, findsOneWidget);
        final planner = t.widget<OculumAttackPlanner>(dialog);
        expect(planner.initialTarget, 'OTHER');
        expect(planner.maximumTargets, 2);
        expect(planner.distinctTargets, true);
        expect(planner.targets.keys, unorderedEquals(['OTHER', 'ENEMY']));
        expect(v.probe.availableArtResource('oculum'), before);
        final second = find.widgetWithText(CheckboxListTile, 'Avversario');
        await _tap(t, second);
        if (result == 'changed target') {
          (v.group['tokens'] as List)[1]['fightInstanceId'] = 'unrelated-fight';
        }
        if (result == 'changed team') {
          (v.group['tokens'] as List)[1]['fightTeamId'] = 'team:blue';
        }
        await _tap(
          t,
          find.text(result == 'cancel' ? 'Annulla' : 'Dichiara e tira'),
        );
        final sent = (v.state.onlineCombatRequests as Map).values
            .whereType<Map>()
            .where((req) => req['sourceTag'] == v.owner);
        final fired = {'attack', 'reaction'}.contains(result);
        for (var i = 0; fired && i < 20 && sent.length < 2; i++) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await _pump(t);
        }
        expect(sent, hasLength(fired ? 2 : 0), reason: '${v.state.logEventi}');
        expect(
          v.probe.availableArtResource('oculum'),
          before - (fired ? price : 0),
        );
        expect(hero['actionUsed'], result == 'attack');
        expect(hero['reactionUsed'], result == 'reaction' ? 1 : 0);
        final restored = CharacterArt.fromJson(v.art.toJson()).riteGrimoire!;
        final page = (restored.toJson()['pages'] as List)[3];
        expect(
          page['cooldown']['remaining'],
          fired ? original.cooldownPerLivello[0].amount : 0,
        );
        if (fired) {
          v.probe.tickEquipmentCooldowns();
          final saved = CharacterArt.fromJson(v.art.toJson()).riteGrimoire!;
          final tick = (saved.toJson()['pages'] as List)[3]['cooldown'];
          expect(tick['remaining'], original.cooldownPerLivello[0].amount - 1);
          expect(sent.map((r) => r['attackGroupId']).toSet(), hasLength(1));
          expect(
            sent.map((r) => r['targetTag']),
            unorderedEquals(['OTHER', 'ENEMY']),
          );
          for (final request in sent) {
            expect(request['abilityName'], contains('Virata a forbice'));
            expect(request['element'], 'vento');
            expect((request['effects'] as List).first['valueExpression'], '4');
          }
        }
        expect(t.takeException(), isNull);
        await _close(t, v);
      },
    );
  }
}
