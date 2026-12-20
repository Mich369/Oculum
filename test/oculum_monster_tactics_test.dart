import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/src/oculum_monster_tactics.dart';

typedef _Row = Map<String, dynamic>;

_Row _exchange(
  int i, {
  bool incoming = false,
  String rival = 'hero',
  String defense = 'riflessi',
  String element = 'fuoco',
  bool? hit,
}) {
  final landed = hit ?? incoming;
  return {
    'id': 'attack-$i',
    'attack': 20,
    'scope': 'room-1',
    'encounterId': 'encounter_1',
    'sourceTag': incoming ? rival : 'monster',
    'targetTag': incoming ? 'monster' : rival,
    'sourceFightInstance': incoming ? 'rival-1' : 'monster-1',
    'targetFightInstance': incoming ? 'monster-1' : 'rival-1',
    'status': 'resolved',
    'outcome': landed ? 'reduced' : 'avoided',
    'choice': 'vc',
    'defenseChoice': defense,
    'element': element,
    if (landed) 'damageReceipt': {'shieldLost': 3, 'hpLost': 0},
  };
}

MonsterTactics _mind(
  int power,
  Iterable<_Row> events, {
  String instance = 'monster-1',
  String scope = 'room-1',
  Map<String, String> rivals = const {'hero': 'rival-1', 'other': 'rival-1'},
}) => MonsterTactics.read(
  power: power,
  scope: scope,
  encounter: 'encounter_1',
  actor: 'monster',
  instance: instance,
  rivals: rivals,
  events: events,
);

int _score(
  MonsterTactics m,
  String move, {
  String target = 'hero',
  String stat = 'vc',
  int cost = 0,
  int effective = 0,
  bool urgent = false,
  bool skill = false,
  bool finisher = false,
}) => m
    .assess(
      move: move,
      base: 100,
      reason: '',
      target: target,
      stat: stat,
      effective: effective,
      costPercent: cost,
      urgent: urgent,
      another: false,
      skill: skill,
      finisher: finisher,
    )
    .score;

void main() {
  test('Confronto 20, 120 e 350 PT su 2, 3 e 4 schivate confermate', () {
    for (final n in [2, 3, 4]) {
      final attacks = List.generate(n, _exchange);
      final weak = _mind(20, attacks),
          trained = _mind(120, attacks),
          veteran = _mind(350, attacks);
      expect(_score(weak, 'attack') < 100, n >= 4);
      expect(_score(trained, 'attack') < 100, n >= 3);
      expect(_score(veteran, 'attack'), lessThan(_score(trained, 'attack')));
      expect(_score(veteran, 'attack', target: 'other'), 100);
      expect(_score(veteran, 'attack', finisher: true), 100);
      expect(_score(veteran, 'weaken', stat: 'riflessi'), greaterThan(100));
      expect(_score(veteran, 'weaken', stat: 'cm'), 100);
      expect(_score(veteran, 'buff', stat: 'tiro_attacco'), greaterThan(100));
      expect(
        _score(_mind(350, [...attacks, _exchange(n, hit: true)]), 'attack'),
        100,
      );
      expect(_score(_mind(350, attacks), 'attack'), _score(veteran, 'attack'));
    }
  });

  test(
    'La scelta cambia solo fra difese legali e comparabili, in base all’elemento osservato',
    () {
      final patterns = [
        for (int i = 0; i < 2; i++) _exchange(i, incoming: true),
      ];
      final strong = _mind(350, patterns), weak = _mind(20, patterns);
      String? choose(
        MonsterTactics m,
        String element,
        Map<String, int> options,
      ) => m.defense(options, rival: 'hero', attack: 'vc', element: element);
      final options = {'riflessi': 17, 'cm': 16};
      expect(choose(strong, 'fuoco', options), 'cm');
      expect(choose(weak, 'fuoco', options), 'riflessi');
      expect(choose(strong, 'gelo', options), 'riflessi');
      expect(choose(strong, 'fuoco', {'riflessi': 17, 'cm': 12}), 'riflessi');
      expect(choose(strong, 'fuoco', {'riflessi': 17}), 'riflessi');
      expect(choose(strong, 'fuoco', {}), isNull);
      expect(options, {'riflessi': 17, 'cm': 16});
      expect(_score(strong, 'guard', urgent: true), greaterThan(100));
      expect(_score(strong, 'weaken', stat: 'danni'), greaterThan(100));
      expect(_score(strong, 'buff', stat: 'cm'), greaterThan(100));
      expect(_score(strong, 'attack'), greaterThan(100));
      for (final row in patterns) {
        row.remove('damageReceipt');
      }
      expect(choose(_mind(350, patterns), 'fuoco', options), 'riflessi');
    },
  );

  test(
    'Alti PT distinguono una cura utile da uno spreco e preferiscono conservare riserve',
    () {
      final m = _mind(350, []);
      int cure(int effective, int cost, {bool urgent = false}) => _score(
        m,
        'heal',
        skill: true,
        cost: cost,
        effective: effective,
        urgent: urgent,
      );
      expect(cure(2, 70), lessThan(100));
      expect(cure(15, 10), greaterThan(cure(16, 90)));
      expect(cure(15, 90, urgent: true), greaterThan(cure(15, 90)));
      expect(
        _score(m, 'attack', skill: true, effective: 15, cost: 2),
        greaterThan(_score(m, 'attack')),
      );
      expect(
        _score(m, 'attack', skill: true, effective: 2, cost: 90),
        lessThan(_score(m, 'attack')),
      );
    },
  );

  test(
    'Scarta dati non osservabili, bozze, eventi di altri duelli e repliche del medesimo attacco',
    () {
      final invalid = <_Row>[
        {'sourceFightInstance': 'previous'},
        {'targetFightInstance': 'other'},
        {'scope': 'room-2'},
        {'encounterId': 'encounter_2'},
        {'kind': 'support'},
        {'kind': 'escape'},
        {'opposedRollDraft': true},
        {'sourceTag': 'other'},
        {'targetTag': 'hidden'},
        {'suppressFx': true},
        {'historicalFx': true},
        {'closedForFightRestart': true},
        {'status': 'pending'},
        {'status': 'cancelled'},
        {'outcome': 'unknown'},
        {'id': ''},
        {'attack': null},
        {'escapeEvent': true},
      ];
      final data = [
        for (var i = 0; i < invalid.length; i++)
          {..._exchange(i), ...invalid[i]},
      ];
      expect(_mind(350, data).observed('hero'), 0);
      data.addAll([
        for (int i = 0; i < 20; i++)
          _exchange(100 + i)..['attackGroupId'] = 'one',
      ]);
      data.addAll(List.filled(200, data.last));
      expect(_mind(350, data).observed('hero'), 1);
      expect(_score(_mind(350, data), 'attack'), 100);
      expect(_mind(350, data, rivals: {}).observed('hero'), 0);
      final old = _mind(350, data, instance: 'monster-2');
      final empty = _mind(350, []);
      expect(old.observed('hero'), 0);
      expect(_score(old, 'attack'), _score(empty, 'attack'));
      expect(_mind(350, data, scope: 'room-3').observed('hero'), 0);
    },
  );

  test(
    'La memoria resta circoscritta agli ultimi scambi e ai 16 rivali recenti',
    () {
      final long = List.generate(500, _exchange);
      final high = _mind(500, long), low = _mind(20, long);
      expect(high.observed('hero'), high.memory);
      expect(high.memory, lessThan(13));
      expect(low.observed('hero'), lessThan(high.memory));
      final crowded = _mind(
        500,
        [for (int i = 0; i < 100; i++) _exchange(i, rival: 'p$i')],
        rivals: {for (int i = 0; i < 100; i++) 'p$i': 'rival-1'},
      );
      expect(crowded.observed('p83'), 0);
      expect(crowded.observed('p84'), 1);
      expect(crowded.observed('p99'), 1);
    },
  );
}
