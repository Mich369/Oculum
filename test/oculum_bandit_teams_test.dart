import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'oculum_errato_veteran_runtime_test.dart' show bandit, victim;

void main() {
  test('Errato non deruba chi appartiene ora alla sua stessa squadra', () {
    expect(
      oculumErratoFightSettlements([
        bandit(oculumErratoMonsterId),
        {...victim(), 'fightTeamId': 'enemy'},
      ]),
      isEmpty,
    );
  });
  test('Una terza squadra in piedi impedisce la rapina fino alla vittoria', () {
    expect(
      oculumErratoFightSettlements([
        bandit(oculumErratoMonsterId),
        victim(),
        {...bandit('altro', tag: 'B'), 'fightTeamId': 'team:rome'},
      ]),
      isEmpty,
    );
  });

  test('Veterano nella terza squadra non potenzia quella che ha lasciato', () {
    final veteran = {
      ...bandit(oculumVeteranErratoMonsterId, tag: 'VET'),
      'fightTeamId': 'team:rame',
    };
    final winners = oculumErratoFightSettlements([
      veteran,
      {...victim(), 'side': 'enemy'},
      {...victim(tag: 'ALLY'), 'fightTeamId': 'team:rame'},
      {...victim(tag: 'N'), 'fightTeamId': 'neutral'},
      {...victim(tag: 'F', status: 'ready'), 'side': 'neutral'},
    ]);
    expect(winners.single['victimTag'], 'HERO');
    expect(winners.single['percent'], 100);
    expect(winners.single['winnerSide'], 'team:rame');
    expect(
      oculumErratoVeteranWillPercent(oculumErratoMonsterId, 'enemy', [veteran]),
      0,
    );
    expect(
      oculumErratoVeteranWillPercent(oculumErratoMonsterId, 'team:rame', [
        veteran,
      ]),
      5,
    );
  });
  test('Un turno supplementare, un neutrale o una evocazione non derubano', () {
    for (final fields in [
      {'temporaryTurn': true},
      {'duplicateAction': true},
      {'fightTeamId': 'neutral'},
      {'isSummon': true},
      {'encounterObject': true},
    ]) {
      expect(
        oculumErratoFightSettlements([
          {...bandit(oculumErratoMonsterId), ...fields},
          victim(),
        ]),
        isEmpty,
      );
    }
  });
  test('Resta compatibile con party e ally prima delle squadre', () {
    final row = oculumErratoFightSettlements([
      bandit(oculumErratoMonsterId, side: 'ally'),
      victim(tag: 'AMICO'),
      {...victim(), 'side': 'enemy'},
    ]).single;
    expect(row['winnerSide'], 'party');
    expect(row['victimTag'], 'HERO');
    expect(row['percent'], 75);
  });
}
