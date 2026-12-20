import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/pages/oculum_dungeon/monster_book.dart';

import 'oculum_oblivion_percentage_parser_test.dart' show cleanFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

const _creature = MonsterBookEntry(
  id: 'test_affinita_alias',
  nameIt: 'Creatura di prova',
  nameEn: 'Test creature',
  descIt: 'Una creatura di prova.',
  descEn: 'A test creature.',
  elementId: 'gelo',
  spriteAssetPath: '',
  isMiniBoss: false,
  isBoss: false,
  isNullFateless: false,
  damageResistancePresets: {
    'ice': 'resistenza',
    'ghiaccio': 'Fragilità',
    'elettrico': 'Fragilità Letale',
    'fulmine': 'immunita',
    'fuoco': 'Normale',
    'ombra': 'rigenerazione',
  },
);

void main() {
  test(
    'explicit aliases win over inferred IDs and preserve the original JSON',
    () {
      final creature = MonsterBookEntry.fromJson(_creature.toJson());
      final original = jsonEncode(creature.toJson());
      final resolved = oculumMonsterResolvedDamagePresets(creature);
      // The first authored alias also wins over the inferred exact key.
      expect(resolved['gelo'], 'resistenza');
      expect(resolved['fulmine'], 'immunita');
      expect(resolved['oscuro'], 'rigenerazione');
      expect(resolved['fuoco'], 'Normale');
      expect(resolved.keys, isNot(contains('ghiaccio')));
      expect(resolved.keys, isNot(contains('elettrico')));
      expect(() => resolved.clear(), throwsUnsupportedError);
      expect(jsonEncode(creature.toJson()), original);
      expect(
        creature.damageResistancePresets,
        _creature.damageResistancePresets,
      );

      final imported = _creature.copyWith(
        damageResistancePresets: {
          ' ': 'Fragilità',
          'fulmine': 'Normale',
          'electric': 'immunita',
          'Fire': '-12,5%',
          'Tipo Locale': 'Valore antico',
        },
      );
      final view = oculumMonsterResolvedDamagePresets(imported);
      expect(view, isNot(contains('sconosciuto')));
      expect(view['fulmine'], 'Normale');
      expect(view['fuoco'], '-12,5%');
      expect(view['tipolocale'], 'Valore antico');
      expect(imported.damageResistancePresets[' '], 'Fragilità');
    },
  );

  test(
    'catalogue resolves aliases exactly as the previous sheet lookup did',
    () {
      for (final creature in defaultMonsterBookEntries) {
        final original = creature.incomingDamageResistancePresets;
        final resolved = oculumMonsterResolvedDamagePresets(creature);
        final ids = original.keys
            .where((key) => key.trim().isNotEmpty)
            .map(oculumNormalizeElementId)
            .toSet();
        expect(resolved.keys.toSet(), ids, reason: creature.id);
        for (final id in ids) {
          String? savedOrAlias(Map<String, String> values) {
            if (values.containsKey(id)) return values[id];
            for (final pair in values.entries) {
              if (oculumNormalizeElementId(pair.key) == id) return pair.value;
            }
            return null;
          }

          expect(
            resolved[id],
            savedOrAlias(creature.damageResistancePresets) ??
                savedOrAlias(original),
            reason: '${creature.id} / $id',
          );
        }
      }
    },
  );

  testWidgets('adaptive attacks compare signed percentages and keep move IDs', (
    tester,
  ) async {
    final (state, probe) = await cleanFight(tester);
    final original = probe.snapshot();
    probe.load({
      ...original,
      'incomingDamagePresets': {
        'ombra': 'Fragilità',
        'fulmine': 'Fragilità Letale',
        'acqua': 'rigenerazione',
        'vento': 'immunita',
      },
      'dannoSubitoPercentualePerTipo': {
        'ice': '+12.5%',
        'roccia': '+12,25%',
        'elettrico': '-12,5%',
        'fuoco': '0%',
      },
    });
    final before = probe.snapshot();
    expect(
      probe.bestIncomingElement(['roccia', 'ghiaccio'], tieIndex: 0),
      'ghiaccio',
    );
    expect(
      probe.bestIncomingElement(['fulmine', 'fuoco'], tieIndex: 0),
      'fuoco',
    );
    expect(probe.bestIncomingElement(['acqua', 'vento'], tieIndex: 0), 'vento');
    expect(probe.cycleBite(lunar: true), 'ombra');
    expect(
      probe.snapshot()['incomingDamagePresets'],
      before['incomingDamagePresets'],
    );
    expect(
      probe.snapshot()['dannoSubitoPercentualePerTipo'],
      before['dannoSubitoPercentualePerTipo'],
    );
    expect(
      probe.snapshot()['incomingDamageElement'],
      before['incomingDamageElement'],
    );

    probe.load({
      ...original,
      'incomingDamagePresets': {'fuoco': 'Fragilità'},
      'dannoSubitoPercentualePerTipo': {'fuoco': 'testo non valido'},
    });
    expect(probe.bestIncomingElement(['aria', 'fuoco'], tieIndex: 0), 'fuoco');
    state.activeStructuredEffects.add(<String, dynamic>{
      'type': 'elemental_resistance',
      'element': 'fuoco',
      'preset': 'Immunità',
      'remaining': 1,
    });
    expect(probe.bestIncomingElement(['fuoco', 'vento'], tieIndex: 0), 'vento');
    expect(state.activeStructuredEffects.last['remaining'], 1);
    await closeFixture(tester, probe);
  });

  testWidgets(
    'Rabbit Hat adapts to one resolved vulnerability and applies its damage',
    (tester) async {
      final (state, probe) = await cleanFight(tester);
      addTearDown(resetMonsterBookEntries);
      final sheet = probe.snapshot()
        ..['monsterBookSourceId'] = _creature.id
        ..['dannoOltreDifesa'] = true
        ..['dannoOltreScudi'] = true
        ..['dannoSubitoPercentualePerTipo'] = {'roccia': '+37,5%'};
      probe.loadCampaign({
        ...probe.campaignSnapshot(),
        'schedePersonaggio': [sheet],
        'schedaCorrente': 0,
        'monsterBookCustomEntries': [_creature.toJson()],
      });
      state.schedePersonaggio[0] = sheet;
      probe.load(sheet);
      probe.recordCurrentEncounter();
      expect(probe.incomingDamagePreset('ghiaccio'), 'Resistenza');
      expect(probe.incomingDamagePreset('elettrico'), 'Immunità');
      expect(probe.incomingDamagePreset('ombra'), 'Rigenerazione');

      final request = <String, dynamic>{
        'id': 'test-hat-alias',
        'sourceTag': 'ENEMY',
        'sourceName': 'Avversario',
        'targetTag': probe.ownerTag(),
        'targetName': 'Creatura di prova',
        'scope': probe.permissionScope,
        'encounterId': probe.activeCombatEncounterId,
        'status': 'pending',
        'kind': 'attack',
        'choice': 'vc',
        'attack': 30,
        'natural': 10,
        'damage': 40,
        'element': 'vento',
        'defenseElement': 'fisico',
        'rabbitHatAdaptRoll': 59,
        'level': 0,
        'grade': 0,
        'difficulty': 'normale',
      };
      state.onlineCombatRequests[request['id']] = request;
      await tester.runAsync(
        () => probe.resolveCombatDefense(request, 'cm', 20),
      );
      expect(request['status'], 'resolved');
      expect(request['rabbitHatElementResolved'], isTrue);
      expect(request['element'], 'roccia');
      expect((request['damageReceipt'] as Map)['hpLost'], 55);
      expect(probe.snapshot()['incomingDamagePresets'], isEmpty);
      expect(probe.snapshot()['dannoSubitoPercentualePerTipo'], {
        'roccia': '+37,5%',
      });
      await closeFixture(tester, probe);
    },
  );
}
