import 'dart:convert';
import 'dart:math' show Random;
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/game/oculus_adventure_catalog.dart';

class _Roll implements Random {
  _Roll(this.values);
  final List<int> values;
  final dice = <int>[];
  @override
  int nextInt(int max) {
    dice.add(max);
    final face = values.removeAt(0);
    expect(face, inInclusiveRange(1, max));
    return face - 1;
  }

  @override
  bool nextBool() => throw UnsupportedError('bool');
  @override
  double nextDouble() => throw UnsupportedError('double');
}

OculusV2 _fresh([int face = 3]) => OculusV2.create(
  name: 'Prova',
  firstSkill: 1,
  specialties: OculusV2.subs.take(2).toList(),
  rng: _Roll([face]),
);
OculusV2 _reopen(OculusV2 pg) =>
    OculusV2.restore(jsonDecode(jsonEncode(pg.data)));

void main() {
  test('L’Open di Nilo disperde la cenere solo quando è quello originale', () {
    final nilo = oculusAdventureCharacters.singleWhere(
      (c) => c['id'] == 'hidenas-04',
    );
    final s = _fresh();
    s.data.addAll({
      'ashCopy': true,
      'open': nilo['open'],
      'openText': nilo['openText'],
    });
    expect(s.useToken(), isTrue);
    expect(s.useOpen(), isFalse);
    expect(s.ashActive, isTrue);
    expect(s.train('Avanza', skill: 1), isTrue);
    expect(s.train('Concludi', skill: 1), isTrue);
    expect(s.train('Apri'), isTrue);
    final custom = _reopen(s);
    custom.data['openText'] = 'Nasconditi nella cenere con la copia.';
    expect(custom.useOpen(), isTrue);
    expect(custom.ashActive, isTrue);
    expect(s.useOpen(), isTrue);
    expect(_reopen(s).ashActive, isFalse);
    expect(s.useToken(), isFalse);
    expect(s.useOpen(), isFalse);
  });
  test(
    'Le Skill usano la propria Stat, i gesti comuni i sottotratti scelti',
    () {
      final s = _fresh();
      s.talent(1)['stat'] = OculusV2.stats.indexOf('Materia');
      s.setDie('Materia', 8);
      final rng = _Roll([8, 2, 4, 1]);
      expect(s.act('Riflessi', base: 7, skill: 1, rng: rng), isTrue);
      expect(s.data['roll']['label'], endsWith('Materia'));
      expect(s.act('Riflessi', base: 3, rng: rng), isTrue);
      expect(s.data['roll']['label'], 'Riflessi');
      expect(rng.dice, [8, 4, 4, 4]);
    },
  );

  test(
    'Tre avventure · trenta personaggi, dodici bestie e ricette compatibili con le regole',
    () {
      final all = oculusAdventureCharacters;
      expect(all.length, greaterThanOrEqualTo(30));
      expect(all.map((e) => e['id']).toSet().length, all.length);
      final groups = <String, int>{};
      for (final c in all) {
        groups.update(c['group'], (n) => n + 1, ifAbsent: () => 1);
        expect(c['name'], isNotEmpty);
        expect(c['difficulty'], inInclusiveRange(1, 3));
        expect(c['dice'], hasLength(4));
        expect(c['talents'], hasLength(3));
        final picks = (c['specialties'] as List).cast<String>();
        expect(picks.toSet().length, picks.length);
        expect(picks.every(OculusV2.subs.contains), isTrue);
        expect(picks.length, 2 + 2 * (c['level'] as int));
        expect(
          c['redImmune'],
          c['group'] == 'Gli Oculus e le loro capacità speciali',
        );
        for (final skill in c['talents']) {
          expect(skill['name'], isNotEmpty);
          expect(skill['stat'], inInclusiveRange(0, 3));
          expect(skill['forms'], hasLength(3));
          expect(skill['forms'], everyElement(isNotEmpty));
        }
        expect(c['open'], isNotEmpty);
        expect(c['openText'], isNotEmpty);
      }
      expect(groups['I sei di Rivaferma'], greaterThanOrEqualTo(6));
      expect(
        groups['Gli Oculus e le loro capacità speciali'],
        greaterThanOrEqualTo(18),
      );
      expect(groups['Hidenas'], greaterThanOrEqualTo(6));
      expect(all.where((e) => e['ashCopy'] == true).single['id'], 'hidenas-04');
      expect(
        all.where((e) => e['clone'] == true).single['name'],
        contains('Ivo'),
      );
      expect(oculusAdventureDrops.length, greaterThanOrEqualTo(12));
      expect(
        oculusAdventureDrops.map((e) => e['id']).toSet().length,
        oculusAdventureDrops.length,
      );
      for (final monster in oculusAdventureDrops) {
        for (final key in [
          'name',
          'meat',
          'material',
          'weapon',
          'armor',
          'shield',
        ]) {
          expect(monster[key], isNotEmpty);
        }
      }
      expect(oculusAdventureRecipes.length, greaterThanOrEqualTo(12));
      for (final pair in oculusAdventureRecipes.indexed) {
        final recipe = pair.$2;
        final parts = (recipe['ingredients'] as List).cast<String>();
        expect(parts.length, inInclusiveRange(2, 3));
        expect(parts.toSet().length, parts.length);
        final pg = _fresh();
        for (final part in parts) {
          pg.changeItem(part, 1);
        }
        expect(pg.craft(pair.$1, expectedVersion: pg.n('bagVersion')), isTrue);
        expect(pg.bag, {recipe['name']: 1});
        expect(pg.data['effects'][recipe['name']], isNotEmpty);
      }
    },
  );

  test(
    'Copia di cenere · arrotonda, conserva la Forza e si esaurisce al primo colpo o a fine scena',
    () {
      final s = _fresh();
      s.data['ashCopy'] = true;
      s.setDie('Materia', 6);
      expect(s.useToken(), isTrue);
      expect(s.useToken(), isFalse);
      final pg = _reopen(s);
      expect(pg.ashActive, isTrue);
      final r = _Roll([2, 5, 4, 6, 6, 1]);
      expect(pg.act('Materia', base: 4, rng: r), isTrue);
      expect(pg.data['roll']['a'], 4);
      expect(pg.data['roll']['b'], 4);
      expect(pg.data['roll']['ash'], 5);
      expect(pg.act('Materia', base: 9, rng: r), isTrue);
      expect(pg.data['roll']['a'], 9);
      expect(pg.data['roll']['b'], 1);
      expect(r.dice, [6, 6, 4, 6, 6, 4]);
      expect(pg.act('Materia', base: 9, rng: r, assist: false), isFalse);
      expect(pg.dismissAsh(), isTrue);
      expect(pg.dismissAsh(), isFalse);
      expect(pg.act('Materia', base: 9, rng: r), isFalse);
      s.endScene();
      expect(s.ashActive, isFalse);
      expect(s.useToken(), isFalse);
    },
  );

  test(
    'Le schede storiche conservano dati ignoti e regole, anche dopo copia e riapertura',
    () {
      final src = {
        'name': 'Ferro',
        'level': 6,
        'skills': ['Lama\nUna descrizione', 'Due', 'Tre', 'Quarta'],
        'titleLevel': 6,
        'extra': {
          'x': [1, 2],
        },
        'artSkills': [
          {
            'name': 'Lama',
            'x': {'v': 4},
          },
          {},
          {},
          {'name': 'Quarta'},
        ],
        'maxLife': 8,
        'life': 3,
        'resilienzaDie': 8,
        'forceDie': 8,
        'activeForce': 'oblio',
        'modalitaMaster': true,
        'sheetTag': 'OLD',
        'missions': [for (var i = 1; i <= 13; i++) 'm$i'],
      };
      final raw = jsonEncode(src);
      final old = oculusNormalizeCharacterData(src);
      expect(oculusIsV2(old), isFalse);
      expect(old['forceDie'], 8);
      expect(old['missions'], hasLength(13));
      expect(old['skills'], hasLength(4));
      expect(old['artSkills'][0]['x']['v'], 4);
      expect(old['artSkills'][3]['name'], 'Quarta');
      final copy = OculusV2.create(
        name: 'Ferro nuovo',
        firstSkill: 2,
        legacy: old,
        specialties: OculusV2.subs.take(2).toList(),
        rng: _Roll([]),
      );
      expect(copy.n('forceDie'), 10);
      expect(copy.n('life'), 3);
      expect(copy.n('maxLife'), 8);
      expect(copy.data['modalitaMaster'], isNull);
      expect(copy.data['sheetTag'], isNull);
      expect(copy.text('notes'), contains('Oblio'));
      expect(copy.text('notes'), contains('Una descrizione'));
      expect(copy.faces('Resilienza'), 8);
      expect(copy.talent(2)['rank'], 1);
      copy.data['future'] = {'field': 'kept'};
      copy.talent(1)['future'] = [42];
      final reopened = _reopen(copy);
      expect(reopened.data, copy.data);
      reopened.talent(1)['future'][0] = 11;
      expect(copy.talent(1)['future'][0], 42);
      old['artSkills'][0]['x']['v'] = 0;
      expect(jsonEncode(src), raw);
      expect(
        oculusNormalizeCharacterData({
          'skills': ['Nome\nTesto'],
        })['artSkills'][0]['name'],
        'Nome',
      );
    },
  );
  test('Dadi, sottotratti, soglie, esiti e due tiri del clone senza Forza', () {
    final s = _fresh(2);
    expect(s.n('maxLife'), 5);
    expect(s.data['dice'], [4, 4, 4, 4]);
    expect(
      (s.data['subDice'] as Map).values.where((v) => v == 6),
      hasLength(2),
    );
    expect(OculusV2.threshold(2, help: true), 2);
    expect(OculusV2.threshold(9, blocked: true), 9);
    expect(OculusV2.threshold(4, help: true, blocked: true), 4);
    s.data['clone'] = true;
    final r = _Roll([3, 5, 4, 2]);
    final sub = OculusV2.subs.first;
    expect(s.act(sub, base: 7, clone: true, rng: r), isFalse);
    expect(s.flag('tokenUsed'), isFalse);
    expect(s.act(sub, base: 4, clone: true, rng: r), isTrue);
    expect(s.data['roll']['outcome'], contains('paghi il prezzo'));
    expect(r.dice, [6, 6]);
    s.endScene(night: true);
    expect(_reopen(s).act(sub, base: 3, clone: true, rng: r), isFalse);
    expect(s.act(sub, base: 3, rng: r), isTrue);
    expect(r.dice, [6, 6, 6, 4]);
    expect(OculusV2.outcome(3, 3, 3, chaos: true), contains('senza prezzo'));
    expect(OculusV2.outcome(1, 2, 3, chaos: true), contains('una sola'));
    expect(OculusV2.outcome(1, 3, 3, chaos: false), contains('quiete'));
    expect(OculusV2.outcome(1, 3, 3, chaos: true), contains('scompiglio'));
  });
  test(
    'Una sola prima Skill, poi imprese distinte. II e III per scena, Open separato per notte',
    () {
      for (var i = 0; i < 3; i++) {
        final pg = OculusV2.create(
          name: 'Esempio',
          specialties: OculusV2.subs.take(2).toList(),
          firstSkill: i,
        );
        expect(
          [for (var j = 0; j < 3; j++) pg.talent(j)['rank']],
          [for (var j = 0; j < 3; j++) i == j ? 1 : 0],
        );
      }
      final s = _fresh();
      expect(s.train(' ', skill: 0), isFalse);
      expect(s.train('Una sfida'), isFalse);
      expect(s.train('Una sfida', skill: 1), isTrue);
      expect(s.train(' una   SFIDA ', skill: 2), isFalse);
      expect(s.train('Altra sfida', skill: 1), isTrue);
      expect(s.train('Una terza', skill: 1), isFalse);
      expect(s.openUnlocked, isFalse);
      expect(s.train('Una terza'), isTrue);
      expect(s.train('Altra ancora', skill: 2), isTrue);
      expect(s.talent(2)['rank'], 1);
      expect(
        s.act('Oculum', base: 6, skill: 1, rank: 3, rng: _Roll([])),
        isFalse,
      );
      expect(s.canUse(1, 3), isTrue);
      expect(
        s.act('Oculum', base: 3, skill: 1, rank: 2, safe: true, rng: _Roll([])),
        isTrue,
      );
      expect(s.canUse(1, 1), isTrue);
      expect(s.canUse(1, 3), isFalse);
      expect(s.useOpen(), isTrue);
      final pg = _reopen(s);
      expect(pg.useOpen(), isFalse);
      expect(pg.canUse(1, 3), isFalse);
      pg.endScene();
      expect(pg.canUse(1, 3), isTrue);
      expect(pg.useOpen(), isFalse);
      pg.endScene(night: true);
      expect(pg.useOpen(), isTrue);
    },
  );
  test(
    'Livelli e Vita conservano le ferite. La Forza segue il PG e non il Titolo',
    () {
      expect(List.generate(13, OculusV2.forceAt), [
        4,
        4,
        6,
        6,
        8,
        8,
        10,
        10,
        10,
        10,
        12,
        12,
        20,
      ]);
      final pg = _fresh();
      final selected = OculusV2.subs.skip(3).take(2).toList();
      pg.hit(2);
      expect(pg.n('life'), 4);
      pg.progress();
      pg.progress();
      final rng = _Roll([5, 1]);
      expect(
        pg.progress(
          stat: 'Resilienza',
          picks: [selected.first, selected.first],
          rng: rng,
        ),
        isFalse,
      );
      expect(
        pg.progress(stat: 'Resilienza', picks: selected, rng: rng),
        isTrue,
      );
      expect(pg.n('level'), 1);
      expect(pg.n('life'), 6);
      expect(pg.n('maxLife'), 8);
      expect(selected.map(pg.faces), [6, 6]);
      pg.progress();
      pg.progress();
      pg.progress(stat: 'Resilienza', picks: selected, rng: rng);
      expect(pg.n('life'), 6);
      expect(pg.n('maxLife'), 8);
      expect(pg.n('forceDie'), 6);
      expect(rng.dice, [6, 8]);
    },
  );
  test('Protezione, soccorso, ultimo tiro, immunità rossa e riposo', () {
    final pg = _fresh(1);
    pg.data['redImmune'] = true;
    expect(pg.changeTrack('red', 1), isFalse);
    expect(pg.changeTrack('purple', 1), isTrue);
    pg.data['armor'] = 'Corazza';
    pg.hit(1, protect: true);
    expect(pg.n('life'), 4);
    expect(pg.hit(1, protect: true), isFalse);
    pg.data['conditions']['Esposto'] = true;
    pg.hit(1);
    expect(pg.n('life'), 2);
    expect(pg.has('Esposto'), isFalse);
    pg.endScene();
    expect(pg.pause(), isTrue);
    expect(pg.pause(), isFalse);
    pg.hit(4);
    expect(pg.act('Materia', base: 3), isFalse);
    expect(pg.rescue(), isTrue);
    pg.hit(1);
    expect(pg.rescue(), isFalse);
    final second = _reopen(pg);
    expect(second.lastStand(rng: _Roll([1, 4])), isTrue);
    expect(second.n('life'), 1);
    expect(second.awake, isFalse);
    expect(pg.lastStand(rng: _Roll([1, 2])), isTrue);
    pg.endScene(night: true);
    expect(pg.flag('retired'), isTrue);
    expect(pg.n('life'), 0);
  });
  test(
    'Ingredienti consumati insieme e una sola volta, effetti conservati',
    () {
      final pg = _fresh();
      final recipe = oculusAdventureRecipes.first;
      final parts = (recipe['ingredients'] as List).cast<String>();
      for (final part in parts.skip(1)) {
        pg.changeItem(part, 2);
      }
      final before = jsonEncode(pg.bag);
      expect(pg.craft(0, expectedVersion: pg.n('bagVersion')), isFalse);
      expect(jsonEncode(pg.bag), before);
      pg.changeItem(parts.first, 2);
      final version = pg.n('bagVersion');
      expect(pg.craft(0, expectedVersion: version), isTrue);
      expect(pg.craft(0, expectedVersion: version), isFalse);
      expect(parts.map(pg.count).every((n) => n == 1), isTrue);
      final opened = _reopen(pg);
      expect(opened.data['effects'][recipe['name']], recipe['effect']);
      expect(opened.count(recipe['name']), 1);
    },
  );
}
