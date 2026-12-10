import 'dart:convert';

import 'package:oculum_rl/game/oculum_lite_run.dart';

// Inventory of actor IDs, not a claim that the game loads eight views for them.
void main() {
  final secretDepths = <String, Set<int>>{};
  final secretBosses = <String>{};
  for (final floor in LiteSecretAct.floors) {
    for (final id in floor.waves.expand((wave) => wave)) {
      secretDepths.putIfAbsent(id, () => {}).add(floor.depth);
    }
    if (floor.encounter case final boss?) {
      secretBosses.add(boss);
      secretDepths.putIfAbsent(boss, () => {}).add(floor.depth);
    }
  }

  final json = {
    'ordineAtlante': [
      for (final heading in LiteActorFacing.values) heading.name,
    ],
    'portata':
        'Enum dei PG, mostri base, fauna riconducibile a LiteAnimal, '
        'compagni e contratti, livree esplicite e ondate dei 33 piani segreti. '
        'Non certifica spawn, art o animazioni; non include combinazioni editor, '
        'tinte procedurali, NPC dei banchi, forme o fauna non enumerata.',
    'pg': [for (final hero in LiteHero.values) hero.name],
    'fauna': [
      for (final animal in LiteAnimal.values)
        {
          'id': animal.name,
          'mostroBase': animal.creature.name,
          'pg': animal.hero.name,
        },
    ],
    'compagni': [
      for (final pet in LiteCompanion.values)
        {'id': pet.name, 'nome': pet.label, 'mostroBase': pet.sprite.name},
    ],
    'contratti': [
      for (final hire in LiteBountyContract.values)
        {'id': hire.name, 'pg': hire.hero.name, 'arma': hire.weapon.name},
    ],
    'mostriBase': [
      for (final kind in LiteEnemyKind.values)
        {
          'id': kind.name,
          'nome': kind.label,
          'idCanonico': ?kind.canonicalId,
          if (kind.boss) 'boss': true,
          if (kind.elite) 'elite': true,
          if (kind.echo) 'eco': true,
          'livreeCanoniche': [
            for (final coat in kind.canonicalLiveries) coat.name,
          ],
        },
    ],
    'incontriSegreti': [
      for (final id in secretDepths.keys.toList()..sort())
        {
          'id': id,
          'piani': secretDepths[id]!.toList(),
          if (secretBosses.contains(id)) 'boss': true,
        },
    ],
  };
  print(const JsonEncoder.withIndent('  ').convert(json));
}
