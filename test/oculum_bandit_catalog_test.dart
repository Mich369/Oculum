import 'dart:convert';

import 'package:oculum/catalog/monsters/monster_book.dart';
import 'package:test/test.dart';

const _small = {
  'scostubanditi',
  'scostubanditi_empatico',
  'scostubandito_errato',
  'scostubandito_veterano_errato',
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
};
const _large = {
  'granscostumato',
  'granscostumato_empatico',
  'granscostumato_elite',
};

void main() {
  test(
    'All authored bandits start nonlethal. Only the three Gran forms have an accident roll',
    () {
      final family = monsterBookEntries.where(
        (m) =>
            m.id.contains('scostu') ||
            '${m.encounterRules['canonicalVariantOf']}'.contains('scostu'),
      );
      expect(family.map((m) => m.id).toSet(), {..._small, ..._large});
      for (final m in family) {
        final restored = MonsterBookEntry.fromJson(
          jsonDecode(jsonEncode(m.toJson())),
        );
        for (final member in [m, restored]) {
          final rules = member.encounterRules;
          expect(rules['nonLethal'], isTrue, reason: m.id);
          expect(rules['killsDefeatedAtFightEnd'], isNot(isTrue), reason: m.id);
          expect(
            rules['accidentalKillChancePercent'] ?? 0,
            _large.contains(m.id) ? 60 : 0,
            reason: m.id,
          );
          expect(
            rules['accidentalKillReductionPerLevel'] ?? 0,
            _large.contains(m.id) ? 10 : 0,
            reason: m.id,
          );
        }
      }
    },
  );

  test(
    'The profiles and cannon state the single enemy-only knockout roll, including training safety',
    () {
      for (final id in _large) {
        final m = monsterBookEntryById(id)!;
        final it = m.descIt.split('Skill per il giocatore').first;
        final en = m.descEn.split('Player skills').first;
        for (final part in [it, en]) {
          for (final marker in [
            '1d100',
            '1–60',
            '60%',
            '61–100',
            '+3',
            '30%',
            '+6',
            '0%',
          ]) {
            expect(part, contains(marker), reason: id);
          }
        }
        expect(it, contains('avversario'));
        expect(it, contains('10 punti percentuali'));
        expect(it, contains('pari o inferiore'));
        expect(en, contains('10 percentage points'));
        expect(en, contains('equal or lower'));
        expect(it, contains('alleati'));
        expect(it, contains('allenamento'));
        expect(it, isNot(contains('Tutti i suoi colpi sono non letali')));
        expect(en, contains('allies'));
        expect(en, contains('training'));
        expect(oculumMonsterNaturalAttitude(m), contains('per errore'));
      }
      final cannon = monsterBookSkillText('gran_cannon_strike');
      expect(cannon, contains('GranScostumato'));
      expect(cannon, contains('60%'));
      expect(cannon, contains('10 punti'));
      expect(cannon, contains('0%'));
      expect(cannon, isNot(contains('I danni possono essere letali')));
    },
  );

  test(
    'Errato victories preserve life and settle theft once the fight ends, with Title Items protected',
    () {
      for (final entry in {
        'scostubandito_errato': 75,
        'scostubandito_veterano_errato': 100,
      }.entries) {
        final m = monsterBookEntryById(entry.key)!;
        final rules = m.encounterRules;
        expect(rules['killsDefeatedAtFightEnd'], false);
        expect(rules['robberyAtFightEnd'], true);
        expect(rules['robberyPercent'], entry.value);
        expect(rules['titleItemsUnstealable'], true);
        final it = m.descIt.split('Skill per il giocatore').first;
        expect(it, contains('${entry.value}%'));
        expect(it, contains('Titoli Item'));
        expect(it, contains('a fine Fight'));
        expect(it, contains('1 Vita'));
        expect(oculumMonsterNaturalAttitude(m), contains('in vita'));
        expect(m.descEn, contains('1 HP'));
        expect(m.descEn, contains('${entry.value}%'));
      }
    },
  );

  test(
    'Normal bandits take 75 percent, both Empathic variants retain their 50 percent and penalty',
    () {
      final ordinary = monsterBookEntryById('scostubanditi')!;
      expect(ordinary.encounterRules['robberyPercent'], 75);
      expect(ordinary.descIt, contains('75%'));
      for (final id in _small) {
        final m = monsterBookEntryById(id)!;
        expect(
          m.descIt.split('Skill per il giocatore').first,
          contains('non letali'),
          reason: id,
        );
        expect(
          m.descEn.split('Player skills').first,
          contains('nonlethal'),
          reason: id,
        );
      }
      for (final id in ['scostubanditi_empatico', 'granscostumato_empatico']) {
        final m = monsterBookEntryById(id)!;
        final rules = m.encounterRules;
        expect(rules['robberyPercent'], 50);
        expect(rules['initiativeName'], isNot(contains('Empatico')));
        expect(rules['empathyBonus'], 6);
        expect(rules['spawnChancePercent'], 10);
        expect(rules['killerObserBase'], 10);
        expect(rules['killerObserPerLevel'], 3);
        expect(m.descIt, contains('50%'));
        expect(m.descEn, contains('50%'));
      }
    },
  );
}
