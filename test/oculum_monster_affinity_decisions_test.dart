import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/pages/oculum_dungeon/monster_book.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;
import 'oculum_oblivion_percentage_parser_test.dart' show cleanFight;

String _base(MonsterBookEntry e) {
  final marker = e.id.indexOf('_variante_');
  if (marker > 0) return e.id.substring(0, marker);
  return e.encounterRules['canonicalVariantOf'] ??
      e.encounterRules['empoweredVariantOf'] ??
      e.id;
}

void main() {
  testWidgets(
    'Ogni lacuna ha una sola decisione e solo quelle attive entrano in scheda',
    (tester) async {
      final (_, probe) = await mountFight(tester);
      final entries = {for (final e in defaultMonsterBookEntries) e.id: e};
      expect(entries.length, defaultMonsterBookEntries.length);
      final rows = File(
        'docs/rinascita/affinita/decisioni.tsv',
      ).readAsLinesSync();
      expect(
        rows.first,
        'id\tgroup\tbaseId\tspeciesNameIt\tnameIt\tkind\telementId\tpreset\tstatus\treasonIt',
      );
      final deployed = <String, Map<String, String>>{};
      for (final line in rows.skip(1)) {
        final fields = line.split('\t');
        expect(fields.length, 10, reason: line);
        // The audit is a historical inventory. Its old rows still have to
        // resolve for existing sheets, even after a form leaves new encounters.
        final id = fields.first;
        if (oculumIsRetiredMonsterId(id)) {
          expect(monsterById(id), isNull);
          entries.putIfAbsent(id, () => oculumSavedMonsterBookEntryById(id)!);
        }
        if (fields[8] != 'attiva') continue;
        final values = deployed.putIfAbsent(fields.first, () => {});
        expect(values.containsKey(fields[6]), isFalse, reason: line);
        values[fields[6]] = fields[7];
      }
      final missing = <(String, String)>{};
      final prior = <String, Set<String>>{};
      final factors = <String, double>{};
      double multiplier(String key) =>
          factors.putIfAbsent(key, () => probe.cataloguePresetMultiplier(key));
      for (final m in entries.values) {
        final rules = Map.of(oculumMonsterResolvedDamagePresets(m));
        // Reconstruct the baseline only after matching every active result.
        for (final pair
            in deployed[m.id]?.entries ?? const <MapEntry<String, String>>[]) {
          expect(rules.remove(pair.key), pair.value, reason: m.id);
        }
        prior[m.id] = {...rules.keys};
        if (!rules.values.any((v) => multiplier(v) > 1)) {
          missing.add((m.id, 'weakness'));
        }
        if (!rules.values.any((v) => multiplier(v) < 1)) {
          missing.add((m.id, 'resistance'));
        }
      }
      final groups = <String, String>{};
      final counts = <String, int>{};
      final candidates = <String>{};
      var visible = 0;
      for (final line in rows.skip(1)) {
        final [
          id,
          group,
          base,
          species,
          name,
          kind,
          key,
          preset,
          status,
          reason,
        ] = line.split(
          '\t',
        );
        final entry = entries[id]!;
        if (entry.visibleInMonsterBook) visible++;
        expect(missing.remove((id, kind)), isTrue, reason: line);
        expect(base, _base(entry), reason: id);
        expect(species, entry.speciesNameIt, reason: id);
        expect(name, entry.nameIt, reason: id);
        expect(int.parse(group), greaterThan(0));
        expect(groups.putIfAbsent(base, () => group), group);
        expect(reason.trim(), isNotEmpty, reason: id);
        counts.update(status, (v) => v + 1, ifAbsent: () => 1);
        if (status == 'neutro') {
          expect([key, preset], ['', '']);
          continue;
        }
        expect(entry.isNpc, isFalse, reason: id);
        expect(oculumDefaultElementIds, contains(key), reason: id);
        expect(oculumNormalizeElementId(key), key);
        expect(prior[id]!.add(key), isTrue, reason: 'Collisione in $line');
        expect(
          preset,
          kind == 'weakness' ? 'Bassa Fragilità' : 'Resistenza Leggera',
        );
        expect(multiplier(preset), kind == 'weakness' ? 1.1 : .9);
        if (status == 'attiva') {
          expect(entry.visibleInMonsterBook, isTrue);
          candidates.add(id);
        }
      }
      expect(missing, isEmpty);
      expect(groups.values.toSet().length, groups.length);
      expect(counts, {'attiva': 253, 'revisione': 449, 'neutro': 102});
      expect(candidates, hasLength(248));
      expect(visible, 802);
      expect(deployed.keys.toSet(), candidates);
      await closeFixture(tester, probe);
    },
  );

  test(
    'Il corpo della variante, la vecchia scheda e il PNG restano separati',
    () {
      final creature = monsterBookEntryById('marshmallow')!;
      final imported = MonsterBookEntry.fromJson(creature.toJson());
      final unchanged = imported.toJson();
      expect(oculumMonsterResolvedDamagePresets(imported), {
        'fuoco': 'Bassa Fragilità',
        'contundente': 'Resistenza Leggera',
      });
      expect(imported.toJson(), unchanged);
      for (final other in [
        creature.copyWith(descIt: 'Un banco di nebbia con due occhi blu.'),
        creature.copyWith(isNpc: true),
        creature.copyWith(id: 'marshmallow_variante_prova'),
      ]) {
        final rules = oculumMonsterResolvedDamagePresets(other);
        expect(rules['fuoco'], isNot('Bassa Fragilità'), reason: other.id);
        expect(
          rules['contundente'],
          isNot('Resistenza Leggera'),
          reason: other.id,
        );
      }
      expect(
        oculumMonsterResolvedDamagePresets(
          creature.copyWith(damageResistancePresets: {'Fire': 'Normale'}),
        )['fuoco'],
        'Normale',
      );
      expect(
        oculumMonsterResolvedDamagePresets(
          monsterBookEntryById('marshmallow_incenerito')!,
        )['fuoco'],
        'resistenza',
      );
      expect(
        oculumMonsterResolvedDamagePresets(
          monsterBookEntryById('weak_horror_ciste')!,
        ),
        {'perforante': 'Bassa Fragilità'},
      );
    },
  );

  testWidgets(
    'Manuale e Fight condiviso rispettano il ±10% e le scelte del Master',
    (tester) async {
      final (state, probe) = await cleanFight(tester);
      final original = probe.snapshot()
        ..['monsterBookSourceId'] = 'marshmallow'
        ..['dannoOltreDifesa'] = true
        ..['dannoOltreScudi'] = true
        ..['dannoSubitoPercentuale'] = '';
      var run = 0;
      Future<void> check(
        String element,
        int expected, {
        Map<String, String> presets = const {},
        Map<String, String> percents = const {},
      }) async {
        final sheet = {
          ...original,
          'incomingDamageElement': element,
          'incomingDamagePresets': {...presets},
          'dannoSubitoPercentualePerTipo': {...percents},
        };
        void load() {
          state.schedePersonaggio[0] = {...sheet};
          probe.load(state.schedePersonaggio[0]);
          probe.recordCurrentEncounter();
        }

        load();
        final before = probe.currentHp();
        await probe.applyDamageInput('40');
        expect(
          before - probe.currentHp(),
          expected,
          reason: 'Manuale $element $presets $percents',
        );
        load();
        expect(probe.currentHp(), before);
        final id = 'reviewed-${run++}';
        final attack = <String, dynamic>{
          'id': id,
          'sourceTag': 'ENEMY',
          'sourceName': 'Provocatore',
          'targetTag': probe.ownerTag(),
          'targetName': 'Marshmallow',
          'scope': probe.permissionScope,
          'encounterId': probe.activeCombatEncounterId,
          'status': 'pending',
          'kind': 'attack',
          'choice': 'vc',
          'attack': 30,
          'natural': 10,
          'damage': 40,
          'element': element,
          'defenseElement': 'fisico',
          'level': 0,
          'grade': 0,
          'difficulty': 'normale',
        };
        state.onlineCombatRequests[id] = attack;
        await tester.runAsync(
          () => probe.resolveCombatDefense(attack, 'cm', 20),
        );
        expect(attack['status'], 'resolved');
        expect(
          (attack['damageReceipt'] as Map)['hpLost'],
          expected,
          reason: 'Fight $element $presets $percents',
        );
        final after = probe.snapshot();
        expect(after['incomingDamagePresets'], presets);
        expect(
          after['dannoSubitoPercentualePerTipo'],
          percents.isEmpty ? null : percents,
        );
      }

      await check('fuoco', 44);
      await check('contundente', 36);
      await check('taglio', 40);
      await check('fuoco', 40, presets: {'fuoco': 'Normale'});
      await check('fuoco', 40, percents: {'Fire': '0%'});
      await check('fuoco', 30, percents: {'fuoco': '-25%'});
      await closeFixture(tester, probe);
    },
  );
}
