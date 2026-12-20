import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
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

CharacterArt _new(CharacterArt source, {required bool defiled}) =>
    oculumRiteEvolve(source, defiled: defiled)
      ..tipo = defiled ? 'Defiled Art' : 'Emblem Art'
      ..riteKind = defiled ? 'defiled' : 'emblem';

Iterable<CharacterArt> _catalog() sync* {
  for (final element in oculumRiteElements) {
    yield* oculumRiteArts(element);
    yield* oculumRiteArts(element, martial: true);
  }
}

num _effect(ArtSkill skill, int form, {bool maximum = true}) {
  final resource = skill.risorsaCostoPerLivello(form);
  final spent = maximum
      ? skill.oculumMassimoPerLivello(form)
      : skill.oculumMinimoPerLivello(form);
  return oculumResolveStructuredEffectRoll(
    skill.effettiEvoluzione(form).first,
    variables: {},
    spentResources: {resource: spent},
    random: Random(26),
  ).value;
}

Future<(dynamic, OculumPerformanceProbe, CharacterArt)> _mount(
  WidgetTester t, {
  bool defiled = true,
}) async {
  _art(t);
  final (s, p) = await mountFight(t);
  final catalog = _catalog().firstWhere(
    (a) =>
        a.tipo == 'Oculum Art' &&
        a.openSkillEffects.first.recipient == 'se_stesso',
  );
  final art = _new(catalog, defiled: defiled)..hasIntegrity = false;
  s.arti
    ..clear()
    ..add(art);
  s.skills.clear();
  s.activeStructuredEffects.clear();
  s.livelloController.text = '20';
  s.oculumController.text = '80';
  s.currentOculumController.text = '80';
  s.masterInitiativeActiveIndex = 0;
  s.masterInitiativeRound = 2;
  final token = s.masterInitiativeTokens.first as Map<String, dynamic>;
  token.addAll({
    'actionUsed': false,
    'reactionPoolInitialized': true,
    'reactionPoolRound': 2,
    'reactionNormalFirstRoundLocked': false,
    'reactionMax': 2,
    'reactionUsed': 0,
    'reactionUsedRound': 2,
    'initialFastReactionExpired': false,
    'reactionFastMax': 1,
    'reactionFastUsed': 0,
    'reactionFastTurnKey': '2',
  });
  p.invalidateDerivedCaches();
  p.recordCurrentEncounter();
  return (s, p, art);
}

Future<void> _confirm(WidgetTester t, Future<void> activation) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  expect(find.byType(AlertDialog), findsOneWidget);
  await t.tap(find.widgetWithText(FilledButton, 'Conferma').last);
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  await activation;
}

void main() {
  test(
    'Tutte le scuole mantengono le tre forme originali. Solo la V supera Emblem III',
    () {
      var count = 0;
      for (final source in _catalog()) {
        count++;
        final old = jsonEncode(source.toJson());
        final e = _new(source, defiled: false);
        final d = _new(source, defiled: true);
        expect(jsonEncode(source.toJson()), old);
        expect(oculumRecognizedArtKind(e), 'emblem');
        expect(oculumRecognizedArtKind(d), 'defiled');
        for (final art in [e, d]) {
          final saved = jsonEncode(art.toJson());
          final loaded = CharacterArt.fromJson(
            jsonDecode(saved) as Map<String, dynamic>,
          );
          expect(jsonEncode(loaded.toJson()), saved, reason: art.nome);
          expect(art.openSkillCooldown!.amount, 4);
          expect(art.openSkillCooldown!.ready, isTrue);
        }
        expect(
          oculumParseAbilityCost(e.openSkill),
          isNull,
          reason: e.openSkill,
        );
        final price = oculumParseAbilityCost(d.openSkill)!;
        expect(
          price.minimum,
          oculumParseAbilityCost(source.openSkill)!.minimum + 2,
        );
        expect(
          price.resource,
          oculumParseAbilityCost(source.openSkill)!.resource,
        );
        for (var k = 0; k < 3; k++) {
          final plain = source.skills[k];
          final emblem = e.skills[k];
          final defiled = d.skills[k];
          for (var f = 1; f <= 3; f++) {
            expect(defiled.testoEvoluzione(f), plain.testoEvoluzione(f));
            expect(
              defiled.effettiEvoluzione(f).first.toJson(),
              plain.effettiEvoluzione(f).first.toJson(),
            );
            expect(
              _effect(emblem, f),
              greaterThan(_effect(plain, f)),
              reason: emblem.testoEvoluzione(f),
            );
            expect(emblem.risorsaCostoPerLivello(f), 'nessuna');
            expect(emblem.oculumMassimoPerLivello(f), 0);
            expect(oculumParseAbilityCost(emblem.testoEvoluzione(f)), isNull);
            expect(
              emblem.cooldownPerLivello[f - 1].amount,
              plain.cooldownPerLivello[f - 1].amount,
            );
            expect(
              emblem.effettiEvoluzione(f).first.valueExpression,
              isNot(contains('stats_skill_spent')),
            );
          }
          expect(_effect(defiled, 4), greaterThan(_effect(defiled, 3)));
          expect(_effect(defiled, 4), lessThanOrEqualTo(_effect(emblem, 3)));
          expect(
            _effect(defiled, 5, maximum: false),
            greaterThan(_effect(emblem, 3)),
            reason: defiled.evo5,
          );
          for (final f in [4, 5]) {
            final text = defiled.testoEvoluzione(f);
            expect(oculumParseAbilityCost(text), (
              minimum: plain.oculumMinimoPerLivello(3) + f - 3,
              maximum: plain.oculumMassimoPerLivello(3) + f - 3,
              resource: plain.risorsaCostoPerLivello(3),
            ), reason: text);
            expect(defiled.tipoPerLivello(f), plain.tipoPerLivello(3));
            expect(
              defiled.unlockRequirementsPerLevel[f - 1]['level'],
              f == 4 ? 15 : 20,
            );
            expect(
              defiled.effettiEvoluzione(f).first.elementType,
              plain.effettiEvoluzione(3).first.elementType,
            );
            expect(
              defiled.effettiEvoluzione(f).first.id,
              isNot(plain.effettiEvoluzione(3).first.id),
            );
            expect(
              defiled.cooldownPerLivello[f - 1].amount,
              plain.cooldownPerLivello[2].amount,
            );
          }
          defiled.cooldownPerLivello[4].activate();
          expect(defiled.cooldownPerLivello[3].ready, isTrue);
          expect(defiled.cooldownPerLivello[2].ready, isTrue);
        }
      }
      expect(count, 366);
    },
  );

  testWidgets(
    'Defiled richiede tutte le V. Forma attiva e cooldown di una singola Skill non ribloccano l’Open',
    (t) async {
      final (s, p, a) = await _mount(t);
      try {
        s.livelloController.text = '19';
        await p.useOpen(0);
        await p.useOpenSkill(0);
        expect(a.openAttiva, isFalse);
        expect(a.openSkillCooldown!.ready, isTrue);
        expect(s.currentOculumController.text, '80');
        s.livelloController.text = '20';
        final last = a.skills.last;
        final fifth = last.evo5;
        last.evo5 = '???';
        await p.useOpen(0);
        expect(a.openAttiva, isFalse);
        last.evo5 = fifth;
        last.unlockRequirementsPerLevel[4]['grade'] = 99;
        await p.useOpen(0);
        expect(a.openAttiva, isFalse);
        last.unlockRequirementsPerLevel[4].remove('grade');
        last.livello = 1;
        last.cooldownPerLivello[4].activate();
        await p.useOpen(0);
        expect(a.openAttiva, isTrue);
        expect(a.openUsedSinceLongRest, isTrue);
        expect(a.openSkillCooldown!.ready, isTrue);
        await p.useOpen(0);
        expect(a.openAttiva, isFalse);
        await p.useOpen(0);
        expect(a.openAttiva, isFalse);
        p.tickOpenRest(longRest: true);
        p.tickOpenRest(longRest: true);
        await p.useOpen(0);
        expect(a.openAttiva, isTrue);
      } finally {
        await closeFixture(t, p);
      }
    },
  );

  for (final defiled in [true, false]) {
    testWidgets(
      '${defiled ? 'Defiled' : 'Emblem'} · Skill Open, pagamento una volta e ricarica propria anche dopo la riapertura',
      (t) async {
        final (s, p, a) = await _mount(t, defiled: defiled);
        try {
          final price = oculumParseAbilityCost(a.openSkill)?.minimum ?? 0;
          await _confirm(t, p.useOpenSkill(0));
          expect(s.currentOculumController.text, '${80 - price}');
          expect(a.openSkillCooldown!.remaining, 4);
          expect(a.openUsedSinceLongRest, isFalse);
          await p.useOpenSkill(0);
          expect(s.currentOculumController.text, '${80 - price}');
          p.load(p.snapshot());
          final saved = s.arti.first as CharacterArt;
          expect(saved.riteKind, a.riteKind);
          expect(saved.openSkillCooldown!.remaining, 4);
          for (var i = 0; i < 4; i++) {
            p.tickEquipmentCooldowns();
          }
          expect(saved.openSkillCooldown!.ready, isTrue);
        } finally {
          await closeFixture(t, p);
        }
      },
    );
  }

  testWidgets(
    'Una vecchia Defiled senza identificatore conserva lo sblocco narrativo originale',
    (t) async {
      final (s, p, a) = await _mount(t);
      try {
        final original = oculumRiteArtByName(a.nome)!
          ..tipo = 'Defiled Art'
          ..hasIntegrity = false;
        s.arti
          ..clear()
          ..add(original);
        s.livelloController.text = '6';
        await p.useOpen(0);
        expect(original.openAttiva, isTrue);
        expect(original.toJson().containsKey('riteKind'), isFalse);
      } finally {
        await closeFixture(t, p);
      }
    },
  );

  for (final defiled in [true, false]) {
    testWidgets(
      '${defiled ? 'Defiled' : 'Emblem'} · scegliendo una forma inferiore l’effetto si applica e va in ricarica',
      (t) async {
        final (s, p, _) = await _mount(t, defiled: defiled);
        try {
          final base = oculumRiteArtByName('Battitori del patibolo')!;
          final art = _new(base, defiled: defiled)..hasIntegrity = false;
          s.arti
            ..clear()
            ..add(art);
          art.integritaCorrente = 0;
          expect(s.artActivationAvailable(0), isTrue);
          final skill = art.skills[1]..livello = defiled ? 5 : 3;
          final cost = skill.oculumMinimoPerLivello(1);
          final activation = p.useArtSkill(0, 1, 1);
          if (defiled) {
            await t.pump();
            await t.pump(const Duration(milliseconds: 400));
            await t.tap(find.text('Attiva e spendi'));
            await t.pump();
            await t.pump(const Duration(milliseconds: 400));
          }
          await activation;
          expect(skill.livello, 1);
          expect(s.currentOculumController.text, '${80 - cost}');
          expect(skill.cooldownPerLivello[0].ready, isFalse);
          expect(s.activeStructuredEffects, isNotEmpty);
          expect(s.risultato, isNot(contains('Livello Skill ridotto')));
          await p.useArtSkill(0, 1, 1, again: true);
          expect(s.currentOculumController.text, '${80 - cost}');
        } finally {
          await closeFixture(t, p);
        }
      },
    );
  }
}
