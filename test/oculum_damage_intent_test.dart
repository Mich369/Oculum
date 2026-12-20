import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'oculum_escape_provoker_test.dart' as fixtures;
import 'oculum_october27_resources_test.dart' show closeFixture;
import 'oculum_protection_wear_test.dart' show prepareProtectionFixture;

const _bandits = [
  'scostubandito_miniera',
  'scostubandito_postea',
  'scostubandito_dune',
  'scostubandito_azzurro',
  'scostubandito_rosa',
  'scostubandito_infernale',
  'scostubandito_caramella',
  'scostubandito_pirata',
  'scostubandito_nuvole',
  'scostubandito_oblio',
  'scostubandito_ferro_lunare',
  'scostubandito_cisterne',
  'scostubandito_isole',
  'scostubandito_ghiacci',
  'scostubandito_traghetto',
  'scostubandito_coro',
  'scostubandito_shadow_hell',
  'scostubandito_soglia',
  'scostubanditi',
  'scostubanditi_empatico',
  oculumErratoMonsterId,
  oculumVeteranErratoMonsterId,
];
const _grans = [
  'granscostumato',
  'granscostumato_elite',
  'granscostumato_empatico',
];

Future<(dynamic, OculumPerformanceProbe)> _ready(
  WidgetTester tester, {
  int level = 5,
  int hp = 16,
}) async {
  final (s, p) = await fixtures.mountFight(tester);
  prepareProtectionFixture(s, p);
  // Random power draws can heal the actor. These cases isolate the blow.
  s.statoForzaPronto = false;
  s.statoForzaAttivo = '';
  s.schedePersonaggio[0]['partialAwakeningHalfHpTriggered'] = true;
  s.activeStructuredEffects.clear();
  s.activeConditions.clear();
  s.inventario.clear();
  s.titoli.clear();
  s.arti.clear();
  s.skills.clear();
  s.fortuna = 0;
  s.livelloController.text = '$level';
  s.currentHpController.text = '$hp';
  s.resilienzaController.text = '10';
  s.currentResilienzaController.text = '10';
  s.scudoOculumController.text = '0';
  s.hpTempController.text = '0';
  s.scudoController.text = '0';
  s.obserController.text = '200';
  p.invalidateDerivedCaches();
  return (s, p);
}

void main() {
  test(
    'Exact count on each of the 100 faces for every pairing of levels 0–20',
    () {
      for (final source in _grans) {
        for (var a = 0; a <= 20; a++) {
          for (var b = 0; b <= 20; b++) {
            final rule = OculumHitIntent(
              monsterId: source,
              attackerLevel: a,
              victimLevel: b,
            );
            final expected = [60, 50, 40, 30, 20, 10, 0][(b - a).clamp(0, 6)];
            var deaths = 0, rolls = 0;
            for (var i = 1; i <= 100; i++) {
              final end = rule.resolve(
                before: 7,
                after: 0,
                rollD100: () {
                  rolls++;
                  return i;
                },
              );
              if (end == OculumHitFate.accident) deaths++;
              if (i == expected || i == expected + 1) {
                expect(
                  end,
                  i == expected
                      ? OculumHitFate.accident
                      : OculumHitFate.captured,
                );
              }
            }
            expect(deaths, expected);
            expect(rolls, expected > 0 ? 100 : 0);
          }
        }
      }
    },
  );

  test(
    'No roll on an ordinary hit, an ally, training, a second fall, or another bandit',
    () {
      int forbidden() => throw StateError('unexpected d100');
      for (final id in [..._bandits, ..._grans]) {
        final mode = OculumHitIntent(monsterId: id);
        expect(
          mode.resolve(before: 20, after: 1, rollD100: forbidden),
          OculumHitFate.normal,
        );
        expect(
          mode.resolve(before: 0, after: 0, rollD100: forbidden),
          OculumHitFate.normal,
        );
        expect(
          mode.resolve(
            before: 1,
            after: 0,
            rollD100: forbidden,
            alreadyCaptured: true,
          ),
          OculumHitFate.captured,
        );
        for (final ally in [true, false]) {
          final safety = OculumHitIntent(
            monsterId: id,
            friendly: ally,
            training: !ally,
          );
          expect(
            safety.resolve(before: 1, after: 0, rollD100: forbidden),
            OculumHitFate.knockout,
          );
        }
      }
    },
  );
  for (final id in _bandits) {
    testWidgets('$id leaves one life and never triggers a death save', (
      tester,
    ) async {
      final (s, p) = await _ready(tester);
      final request = <String, dynamic>{
        'id': 'bandit',
        'sourceMonsterBookId': id,
        'sourceTag': 'ENEMY',
        'level': 7,
        'nonLethalAttack': false,
      };
      await p.hitWithMode(9000, request);
      p.scostuSyncDeath();
      final hero = s.masterInitiativeTokens.first as Map<String, dynamic>;
      expect(hero['scostuNonLethalDowned'], true);
      expect(hero['status'], 'downed');
      expect(p.currentHp(), 1);
      expect(request['granAccidentD100'], isNull);
      p.tryDeathRoll();
      p.tryMasterDeathRoll(hero);
      expect(p.currentHp(), 1);
      expect(s.feriteMorte, 0);
      expect(s.volontaVitale, 0);
      expect(hero['deathWounds'], 0);
      final kept = s.obserController.text;
      await p.hitWithMode(9000, {...request, 'id': 'again'});
      expect(s.obserController.text, kept);
      expect(p.currentHp(), 1);
      s.currentHpController.text = '5';
      p.scostuSyncDeath();
      expect(hero['downed'], false);
      expect(hero['scostuNonLethalDowned'], isNull);
      await closeFixture(tester, p);
    });
  }
  for (final (target, face, odds, killed, id) in [
    (5, 60, 60, true, _grans.first),
    (5, 61, 60, false, 'granscostumato_elite'),
    (10, 10, 10, true, 'granscostumato_elite'),
    (5, 61, 60, false, _grans.first),
    (8, 30, 30, true, _grans.last),
    (8, 31, 30, false, _grans.last),
    (11, 1, 0, false, _grans.first),
    (2, 61, 60, false, _grans.last),
  ]) {
    testWidgets('Gran $id against level $target, face $face at $odds percent', (
      tester,
    ) async {
      final (s, p) = await _ready(tester, level: target);
      final req = <String, dynamic>{
        'id': 'gran-hit',
        'sourceTag': 'ENEMY',
        'sourceMonsterBookId': id,
        'level': 5,
      };
      p.recordedGranFace('gran-hit', face);
      await p.hitWithMode(9000, req);
      p.scostuSyncDeath();
      expect(p.currentHp(), killed ? 0 : 1);
      expect(s.feriteMorte, killed ? 3 : 0);
      expect(req['granAccidentChance'], odds == 0 ? isNull : odds);
      expect(req['granAccidentD100'], odds == 0 ? isNull : face);
      expect(
        s.masterInitiativeTokens.first['status'],
        killed ? 'dead' : 'downed',
      );
      final after = s.obserController.text;
      if (killed || id != 'granscostumato_empatico') expect(after, '200');
      final second = <String, dynamic>{...req, 'id': 'extra'}
        ..remove('granAccidentD100');
      await p.hitWithMode(9000, second);
      expect(second['granAccidentD100'], isNull);
      expect(p.currentHp(), killed ? 0 : 1);
      expect(s.feriteMorte, killed ? 3 : 0);
      expect(s.obserController.text, after);
      await closeFixture(tester, p);
    });
  }
  testWidgets('Real roll remains the same after a saved packet is retried', (
    tester,
  ) async {
    final (s, p) = await _ready(tester);
    final req = <String, dynamic>{
      'id': 'gran-hit',
      'sourceTag': 'ENEMY',
      'sourceMonsterBookId': _grans.first,
      'level': 5,
    };
    await p.hitWithMode(9000, req);
    final int face = req['granAccidentD100'];
    expect(face, inInclusiveRange(1, 100));
    p.saveSheet();
    final recovered =
        jsonDecode(jsonEncode(p.snapshot())) as Map<String, dynamic>;
    s.schedePersonaggio[0] = recovered;
    p.load(recovered);
    s.currentHpController.text = '14';
    s.feriteMorte = 0;
    s.personaggioCaduto = false;
    p.scostuSyncDeath();
    final retry = <String, dynamic>{...req}..remove('granAccidentD100');
    await p.hitWithMode(9000, retry);
    expect(retry['granAccidentD100'], face);
    await closeFixture(tester, p);
  });
  testWidgets(
    'Unarmed KO preserves money, no death roll, later real wounds work',
    (tester) async {
      final (s, p) = await _ready(tester);
      await p.hitWithMode(9000, {'id': 'one', 'nonLethalAttack': true});
      expect(p.currentHp(), 0);
      expect(p.snapshot()['friendlyFireDowned'], true);
      expect(s.obserController.text, '200');
      expect(s.personaggioCaduto, true);
      p.tryDeathRoll();
      expect(s.feriteMorte, 0);
      expect(s.volontaVitale, 0);
      await p.hitWithMode(9000, {'id': 'two', 'nonLethalAttack': true});
      expect(p.snapshot()['friendlyFireDowned'], true);
      await p.hitWithMode(9000, {'id': 'three', 'nonLethalAttack': false});
      expect(p.snapshot()['friendlyFireDowned'], isNot(true));
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'Sheet preferences survive switching, a JSON round trip and a manual KO',
    (tester) async {
      final (s, p) = await _ready(tester);
      expect(p.getDamageIntent(), false);
      expect(p.getDamageIntent(manual: true), false);
      final other = jsonDecode(jsonEncode(p.snapshot())) as Map<String, dynamic>
        ..['sheetTag'] = 'HERO-B'
        ..['id'] = 'HERO-B';
      p.setDamageIntent(true);
      p.saveSheet();
      final restored =
          jsonDecode(jsonEncode(p.snapshot())) as Map<String, dynamic>;
      s.schedePersonaggio.add(other);
      s.schedaCorrente = 1;
      p.load(other);
      expect(p.getDamageIntent(), false);
      p.setDamageIntent(true, manual: true);
      p.saveSheet();
      expect(p.getDamageIntent(), false);
      s.schedePersonaggio[0] = restored;
      s.schedaCorrente = 0;
      p.load(restored);
      expect(p.getDamageIntent(), true);
      expect(p.getDamageIntent(manual: true), false);
      s.schedaCorrente = 1;
      p.load(s.schedePersonaggio[1]);
      expect(p.getDamageIntent(manual: true), true);
      await p.applyDamageInput('9000');
      expect(p.currentHp(), 0);
      expect(s.obserController.text, '200');
      expect(p.snapshot()['friendlyFireDowned'], true);
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'A preference for pulling punches cannot protect against someone else',
    (tester) async {
      final (_, p) = await _ready(tester);
      p.setDamageIntent(true);
      p.setDamageIntent(true, manual: true);
      await p.hitWithMode(9000, {'id': 'other', 'sourceTag': 'ENEMY'});
      expect(p.currentHp(), 0);
      expect(p.snapshot()['friendlyFireDowned'], isNot(true));
      await closeFixture(tester, p);
    },
  );
}
