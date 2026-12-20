import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/stage.dart';
import 'package:oculum/main.dart';
import 'package:oculum/pages/oculum_dungeon/monster_book.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_eiva_integration_test.dart' show openEivaForTest;
import 'oculum_monster_reactions_test.dart' show mountedMonster;
import 'oculum_october27_resources_test.dart' show closeFixture;

const _postea = 'scostubandito_postea';

CharacterArt _bookArt() => oculumMonsterBookImportArt(monsterById(_postea)!)!;

int _skillIndex(CharacterArt art) => art.skills.indexWhere(
  (skill) =>
      skill.effettiEvoluzione(1).any((e) => e.target == 'scostu_postea_pack'),
);

OculumStructuredEffect _pack([int form = 1]) {
  final art = _bookArt();
  return art.skills[_skillIndex(art)].effettiEvoluzione(form).single;
}

Future<(dynamic, OculumPerformanceProbe)> _setup(WidgetTester tester) async {
  final (s, p) = await mountFight(tester);
  final sheet = p.snapshot()
    ..addAll({
      'monsterBookSourceId': _postea,
      'nome': 'Vedetta di Postea',
      'tipoScheda': 'Mostro',
      'materia': '16',
      'currentMateria': '16',
      'resilienza': '10',
      'currentResilienza': '10',
      'currentHp': '12',
      'livello': '3',
      'grado': '1',
      'arti': [_bookArt().toJson()],
      'notePersonaggio': 'testo privato di esempio',
    });
  s.schedePersonaggio[0] = sheet;
  p.load(sheet);
  p.invalidateDerivedCaches();
  s.masterInitiativeTokens.first.addAll(<String, dynamic>{
    'monsterBookId': _postea,
    'fightTeamId': 'team:3',
    'fightInstanceId': 'unit-wolves-A',
    'currentHp': 12,
    'maxHp': 120,
  });
  return (s, p);
}

List<Map<String, dynamic>> _tokens(dynamic s) =>
    (s.masterInitiativeTokens as List).cast<Map<String, dynamic>>();

List<Map<String, dynamic>> _wolves(dynamic s) =>
    _tokens(s).where((m) => m['summonKind'] == oculumPosteaWolfKind).toList();

void main() {
  testWidgets(
    'Eiva · solo il Master può passare alla coppia autentica senza avanzare il turno',
    (tester) async {
      final (s, probe, owner, _, _, tokens, _) = await openEivaForTest(
        tester,
        false,
      );
      final p = probe as OculumPerformanceProbe;
      try {
        s.datiCaricati = false;
        s.schedePersonaggio.first['monsterBookSourceId'] = _postea;
        s.tipoSchedaController.text = 'Mostro';
        p.applyEffects([_pack()]);
        final pack = _wolves(s);
        expect(pack, hasLength(2));
        final tag = pack.first['sheetTag'] as String;
        final other = pack.last['sheetTag'] as String;
        pack.last['summonInstanceId'] = 'foreign-copy';
        p.recordCurrentEncounter();
        s.notifyActiveSheetSummaryChanged();
        Future<void> pump() async {
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 490));
        }

        Future<void> tap(String key) async {
          final target = find.byKey(ValueKey(key));
          expect(target, findsWidgets, reason: key);
          await tester.ensureVisible(target.first);
          await tester.pump();
          await tester.tap(target.first);
          await pump();
        }

        await pump();
        await tap('eiva_participants');
        await tap('eiva_participant_$other');
        expect(find.byKey(ValueKey('eiva_control_$other')), findsNothing);
        await tester.binding.handlePopRoute();
        await pump();
        await tap('eiva_participants');
        await tap('eiva_participant_$tag');
        await tap('eiva_control_$tag');
        for (int n = 0; n < 4; n++) {
          await pump();
        }
        expect(p.ownerTag(), tag);
        expect(tester.widget<EivaStage>(find.byType(EivaStage)).active, owner);
        expect(tokens[s.masterInitiativeActiveIndex as int]['sheetTag'], owner);
        expect(
          (s.skills as List).cast<CharacterSkill>().first.id,
          'postea_morso_a_morsa',
        );
        await tester.binding.handlePopRoute();
        await pump();
      } finally {
        await closeFixture(tester, p);
      }
    },
  );
  testWidgets(
    'Una reazione automatica del lupo è non letale e non consuma il turno',
    (tester) async {
      final (s, p) = await mountedMonster(tester);
      try {
        s.schedePersonaggio.first['monsterBookSourceId'] = _postea;
        s.tipoSchedaController.text = 'Mostro';
        final tokens = _tokens(s);
        final master = tokens.first;
        final enemy = tokens.last;
        p.applyEffects([_pack()]);
        final pack = _wolves(s);
        expect(pack, hasLength(2));
        final actor = pack.first;
        actor.addAll({
          'reactionPoolInitialized': true,
          'reactionMax': 1,
          'reactionUsedRound': 1,
          'reactionPoolRound': 1,
          'reactionUsed': 0,
          'reactionNormalFirstRoundLocked': false,
          'initialFastReactionExpired': true,
          'reactionFastUsed': 0,
          'fastReactionPersonalTurnRound': 1,
          'actionTurnRound': 1,
          'actionUsed': true,
        });
        tokens
          ..clear()
          ..addAll([master, actor, enemy, pack.last]);
        s.masterInitiativeActiveIndex = 0;
        p.recordCurrentEncounter();
        p.turn();
        final packet = (s.onlineCombatRequests as Map).values.single as Map;
        expect(packet['sourceTag'], actor['sheetTag']);
        expect(packet['targetTag'], enemy['sheetTag']);
        expect(packet['activityResource'], 'reazione');
        expect(packet['nonLethalAttack'], true);
        expect(actor['posteaWolfTurnsRemaining'], 2);
        expect(p.ownerTag(), master['sheetTag']);
        expect(actor['actionUsed'], isNot(true));
      } finally {
        await closeFixture(tester, p);
      }
    },
  );
  for (int form = 1; form <= 3; form++) {
    testWidgets('Forma $form · una sola Azione, Materia e CD4 condiviso', (
      tester,
    ) async {
      final (s, p) = await _setup(tester);
      try {
        final art = s.arti.first as CharacterArt;
        final skill = art.skills[_skillIndex(art)];
        expect(skill.oculumMinimoPerLivello(form), form + 1);
        if (form == 3) {
          // The third form is unlocked at level six in the actual Book.
          await p.useArtSkill(0, _skillIndex(art), form);
          expect(_wolves(s), isEmpty);
          expect(p.resourceCurrent('materia'), 16);
          s.livelloController.text = '6';
          p.invalidateDerivedCaches();
        }
        final cast = p.useArtSkill(0, _skillIndex(art), form);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        final duplicate = p.useArtSkill(0, _skillIndex(art), form);
        await duplicate;
        final yes = find.text('Conferma');
        expect(
          yes,
          findsOneWidget,
          reason:
              '${s.risultato} · ${s.logEventi.take(4).toList()} · ${art.inUso}',
        );
        await tester.tap(yes);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await cast;
        expect(
          _wolves(s),
          hasLength(2),
          reason: '${s.risultato} · ${s.logEventi.take(4).toList()}',
        );
        expect(p.resourceCurrent('materia'), 15 - form);
        expect(skill.cooldownPerLivello.take(3).map((cd) => cd.remaining), [
          4,
          4,
          4,
        ]);
        expect(
          _tokens(
            s,
          ).singleWhere((t) => t['sheetTag'] == p.ownerTag())['actionUsed'],
          true,
        );
        await p.useArtSkill(0, _skillIndex(art), form, again: true);
        expect(p.resourceCurrent('materia'), 15 - form);
        expect(_wolves(s), hasLength(2));
      } finally {
        await closeFixture(tester, p);
      }
    });
  }
  for (final reason in ['Master', 'Fight', 'annulla']) {
    testWidgets('Nessuna spesa con finestra aperta e cambio $reason', (
      tester,
    ) async {
      final (s, p) = await _setup(tester);
      try {
        final art = s.arti.first as CharacterArt;
        final skill = art.skills[_skillIndex(art)];
        final cast = p.useArtSkill(0, _skillIndex(art), 1);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        final owner = _tokens(s).first;
        if (reason == 'Master') s.modalitaMaster = false;
        if (reason == 'Fight') owner['fightInstanceId'] = 'unit-wolves-B';
        await tester.tap(
          find.text(reason == 'annulla' ? 'Annulla' : 'Conferma'),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await cast;
        expect(_wolves(s), isEmpty);
        expect(p.resourceCurrent('materia'), 16);
        expect(owner['actionUsed'], isNot(true));
        expect(skill.cooldownPerLivello.every((cd) => cd.ready), true);
      } finally {
        await closeFixture(tester, p);
      }
    });
  }

  testWidgets('Il lupo riaperto prepara un solo morso al Plasma', (
    tester,
  ) async {
    final (s, p) = await _setup(tester);
    try {
      p.applyEffects([_pack(2)]);
      final state =
          jsonDecode(jsonEncode(p.campaignSnapshot())) as Map<String, dynamic>;
      p.loadCampaign({...state, 'schedaCorrente': 1});
      final skill = (s.skills as List).cast<CharacterSkill>().singleWhere(
        (skill) => skill.id == 'postea_morso_a_morsa',
      );
      final wolf = _wolves(s).singleWhere((w) => w['sheetTag'] == p.ownerTag());
      expect(p.maximumHp(), wolf['maxHp']);
      expect(p.currentHp(), wolf['currentHp']);
      expect(p.snapshot()['nonLethalAttack'], true);
      expect(p.movement(), greaterThan(30));
      final before = p.damageTotal();
      final use = p.useCharacterSkill(skill);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final yes = find.text('Conferma');
      if (yes.evaluate().isNotEmpty) {
        await tester.tap(yes.last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }
      await use;
      final effect = (s.activeStructuredEffects as List)
          .whereType<Map>()
          .singleWhere((e) => e['effectId'] == skill.id);
      expect(effect['type'], 'danno');
      expect(effect['mode'], 'prossima_azione');
      expect(effect['element'], 'plasma');
      expect(effect['value'], 2);
      expect(skill.equipaggiata, true);
      expect(p.damageTotal(), before + 2);
      expect(p.consumeNextAttackEffects(), true);
      expect(p.damageTotal(), before);
      expect(p.consumeNextAttackEffects(), false);
      expect(wolf['actionUsed'], isFalse);
    } finally {
      await closeFixture(tester, p);
    }
  });

  testWidgets('Servizio indipendente, due turni per lupo e nessun rinnovo', (
    tester,
  ) async {
    final (s, p) = await _setup(tester);
    try {
      final owner = p.ownerTag();
      s.combatSupportTargeting = true;
      final messages = p.applyEffects([_pack()]);
      s.combatSupportTargeting = false;
      expect(messages.single, contains('Due lupi'));
      expect(s.schedePersonaggio, hasLength(3));
      final pack = _wolves(s);
      expect(pack, hasLength(2));
      expect(pack.map((e) => e['sheetTag']).toSet(), hasLength(2));
      expect(pack.map((e) => e['summonInstanceId']).toSet(), hasLength(2));
      expect(
        _tokens(s)[s.masterInitiativeActiveIndex as int]['sheetTag'],
        owner,
      );
      for (final w in pack) {
        expect(w['fightTeamId'], 'team:3');
        expect(w['fightInstanceId'], 'unit-wolves-A');
        expect(w['summonerTag'], owner);
        expect(w['actionUsed'], isFalse);
        expect(w['initiativeRoll'], inInclusiveRange(1, 20));
        expect(w['posteaWolfTurnsRemaining'], 2);
        expect(w['currentOculum'], 0);
        expect(w['monsterBookId'], isNull);
        expect(w['notes'], isNot(contains('privato')));
      }
      List<Map> visibleWolves() {
        p.recordCurrentEncounter();
        final public = p.publicEncounter(s.masterInitiativeGroups.first);
        return (public['tokens'] as List)
            .whereType<Map>()
            .where((e) => e['isSummon'] == true)
            .toList();
      }

      for (final w in pack) {
        w['side'] = 'enemy';
      }
      final masked = visibleWolves();
      expect(masked, hasLength(2));
      for (final token in masked) {
        expect(token['name'], '???');
        expect(token['summonKind'], isNull);
        expect(token['summonerTag'], isNull);
        expect(token['posteaWolfTurnsRemaining'], isNull);
      }
      for (final w in pack) {
        w['nameRevealed'] = true;
      }
      final shared = visibleWolves();
      expect(shared, hasLength(2));
      expect(shared.first['summonKind'], oculumPosteaWolfKind);
      expect(shared.first['posteaWolfTurnsRemaining'], 2);
      final first = pack.first;
      final second = pack.last;
      p.completeParticipantTurn(
        _tokens(s).indexWhere((w) => w['sheetTag'] == owner),
      );
      expect(first['posteaWolfTurnsRemaining'], 2);
      p.completeParticipantTurn(_tokens(s).indexOf(first));
      expect(first['posteaWolfTurnsRemaining'], 1);
      expect(second['posteaWolfTurnsRemaining'], 2);
      final roundTrip =
          jsonDecode(jsonEncode(p.campaignSnapshot())) as Map<String, dynamic>;
      p.loadCampaign(roundTrip);
      final returned = _wolves(
        s,
      ).singleWhere((w) => w['sheetTag'] == first['sheetTag']);
      expect(returned['posteaWolfTurnsRemaining'], 1);
      p.completeParticipantTurn(_tokens(s).indexOf(returned));
      expect(returned['status'], 'expired');
      expect(returned['currentHp'], 0);
      expect(p.applyEffects([_pack(3)]).single, contains('già in campo'));
      expect(_wolves(s), hasLength(2));
      final alive = _wolves(s).singleWhere((w) => w['summonExpired'] != true);
      expect(alive['posteaWolfTurnsRemaining'], 2);
      p.completeParticipantTurn(_tokens(s).indexOf(alive));
      p.completeParticipantTurn(_tokens(s).indexOf(alive));
      expect(alive['status'], 'expired');
      expect(_wolves(s).every((w) => w['summonExpired'] == true), isTrue);
      for (final sheet in (s.schedePersonaggio as List).skip(1)) {
        expect(sheet['inMasterParty'], false);
        expect(sheet['summonExpired'], true);
        expect(sheet['currentHp'], '0');
      }
    } finally {
      await closeFixture(tester, p);
    }
  });

  testWidgets(
    'Nessuna evocazione da ospite, altra specie, ricevuta o fuori Fight',
    (tester) async {
      final (s, p) = await _setup(tester);
      try {
        s.modalitaMaster = false;
        p.applyEffects([_pack()]);
        s.modalitaMaster = true;
        s.schedePersonaggio[0]['monsterBookSourceId'] = 'scostubanditi';
        p.applyEffects([_pack()]);
        s.schedePersonaggio[0]['monsterBookSourceId'] = _postea;
        p.applyRewardEffects([_pack()], {'sourceTag': p.ownerTag()});
        p.applyEffects([_pack()..valueExpression = '0']);
        p.applyEffects([_pack()..recipient = 'alleato']);
        s.masterInitiativeGroups.first['fightStarted'] = false;
        p.applyEffects([_pack()]);
        expect(_wolves(s), isEmpty);
        expect(s.schedePersonaggio, hasLength(1));
        expect(p.resourceCurrent('materia'), 16);
      } finally {
        await closeFixture(tester, p);
      }
    },
  );

  for (final status in ['downed', 'fled', 'removed', 'closed']) {
    testWidgets('Spegnimento del branco · $status', (tester) async {
      final (s, p) = await _setup(tester);
      try {
        expect(p.applyEffects([_pack(2)]).single, contains('Due lupi'));
        final tokens = _tokens(s);
        final handler = tokens.singleWhere(
          (t) => t['sheetTag'] == p.ownerTag(),
        );
        final wolves = _wolves(s);
        if (status == 'closed') {
          p.clearMasterBoardForTest();
        } else {
          if (status == 'removed') {
            tokens.remove(handler);
          } else {
            handler['status'] = status;
            handler['outsideFight'] = status == 'fled';
          }
          p.normalizeInitiative();
        }
        expect(wolves.every((t) => t['status'] == 'expired'), isTrue);
        expect(
          (s.schedePersonaggio as List)
              .skip(1)
              .every(
                (m) => m['summonExpired'] == true && m['currentHp'] == '0',
              ),
          isTrue,
        );
      } finally {
        await closeFixture(tester, p);
      }
    });
  }

  testWidgets('Il morso non uccide e non applica il furto della vedetta', (
    tester,
  ) async {
    final (s, p) = await _setup(tester);
    try {
      p.applyEffects([_pack()]);
      final tag = _wolves(s).first['sheetTag'];
      s.currentHpController.text = '12';
      s.scudoOculumController.text = '0';
      s.scudoController.text = '0';
      s.hpTempController.text = '0';
      s.obserController.text = '200';
      // A guaranteed hit for the KO check, without a random lucky dodge
      // or automatic Oculum parry on this synthetic target.
      s.fortuna = 0;
      s.karmaController.text = '-1';
      s.oculumController.text = '0';
      s.currentOculumController.text = '0';
      for (final dynamic stat in s.hiddenEyeStats) {
        if (const {'resistenza', 'riflessi'}.contains(stat.id)) {
          stat.valore = -50;
        }
      }
      s.schedePersonaggio[0]['partialAwakeningHalfHpTriggered'] = true;
      p.invalidateDerivedCaches();
      expect(p.subtraitValue('fortuna'), lessThanOrEqualTo(0));
      final hit = <String, dynamic>{
        'id': 'wolf-bite',
        'sourceTag': tag,
        'sourceMonsterBookId': 'granscostumato_empatico',
        'nonLethalAttack': false,
      };
      await p.hitWithMode(9000, hit);
      p.scostuSyncDeath();
      expect(s.obserController.text, '200');
      expect(s.feriteMorte, 0);
      expect(hit['granAccidentD100'], isNull);
      final target = _tokens(
        s,
      ).singleWhere((t) => t['sheetTag'] == p.ownerTag());
      expect(target['scostuNonLethalDowned'], isNot(true));
      expect(target['friendlyFireDowned'], true);
      expect(_wolves(s).every((w) => w['summonExpired'] == true), isTrue);
      expect(target['status'], 'downed');
      p.tryDeathRoll();
      expect(s.feriteMorte, 0);
    } finally {
      await closeFixture(tester, p);
    }
  });

  testWidgets('Le forme migliorano il morso e la velocità. KO individuale', (
    tester,
  ) async {
    final (s, p) = await _setup(tester);
    try {
      int oldMove = 0;
      int oldBonus = 0;
      for (var form = 1; form <= 3; form++) {
        p.applyEffects([_pack(form)]);
        final pack = _wolves(
          s,
        ).where((w) => w['summonExpired'] != true).toList();
        expect(pack, hasLength(2));
        final i = (s.schedePersonaggio as List).length - 1;
        final sheet = s.schedePersonaggio[i] as Map<String, dynamic>;
        expect(
          oculumSheetHpMaximum(sheet),
          int.parse(sheet['currentHp'] as String),
        );
        expect(sheet['oculum'], '0');
        expect(sheet['nonLethalAttack'], true);
        expect(sheet['monsterBookSourceId'], isNull);
        final bite = CharacterSkill.fromJson((sheet['skills'] as List).single);
        expect(bite.nome, 'Morso a morsa');
        final hit = bite.forme.single.effettiStrutturati.single;
        expect(hit.valueExpression, '$form');
        expect(hit.elementType, 'plasma');
        expect(hit.recipient, 'nemico');
        expect(hit.maximumTargets, 1);
        expect(p.sheetMovement(i), greaterThan(oldMove));
        oldMove = p.sheetMovement(i);
        expect(pack.first['initiativeBase'], greaterThan(oldBonus));
        oldBonus = pack.first['initiativeBase'] as int;
        pack.first['currentHp'] = 0;
        p.normalizeInitiative();
        expect(pack.first['status'], 'expired');
        expect(pack.last['summonExpired'], isNot(true));
        pack.last['currentHp'] = 0;
        p.normalizeInitiative();
      }
    } finally {
      await closeFixture(tester, p);
    }
  });
}
