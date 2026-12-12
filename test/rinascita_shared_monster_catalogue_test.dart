import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/catalog/monsters/monster_book.dart' as catalog;
import 'package:oculum/catalog/monsters/drops.dart' as drops;
import 'package:oculum/catalog/monsters/skills.dart' as skills;
import 'package:oculum/catalog/monsters/legacy_monster_sources.dart' as seeds;
import 'package:oculum/pages/oculum_dungeon/monster_book.dart' as legacy;
import 'package:oculum/pages/oculum_dungeon/drops.dart' as legacy_drops;
import 'package:oculum/pages/oculum_dungeon/skills.dart' as legacy_skills;
import 'package:oculum/game/hero_path/hero_content.dart' as hero;
import 'package:oculum/game/hero_path/oculus_rules.dart' as legacy_oculus;
import 'package:oculum/game/oculus_rules.dart' as oculus;

void main() {
  tearDown(catalog.configureMonsterBookEntries);

  test('historical monster and drop IDs remain resolvable', () {
    final golden =
        jsonDecode(
              File(
                'test/fixtures/rinascita_monster_drop_ids_20261210.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;
    final ids = golden['monsterDropIds'] as Map<String, dynamic>;
    expect(ids, hasLength(1292));
    for (final row in ids.entries) {
      final monster = catalog.oculumSavedMonsterBookEntryById(row.key);
      expect(monster, isNotNull, reason: 'Saved monster ID: ${row.key}');
      expect(
        monster!.dropIds,
        containsAll(row.value as List),
        reason: 'Discovered drop IDs for ${row.key}',
      );
    }
  });

  test(
    'legacy and canonical imports share customization and catalogue state',
    () {
      expect(
        identical(catalog.monsterBookEntries, legacy.monsterBookEntries),
        isTrue,
      );
      expect(
        identical(
          drops.monsterDropDefinitions,
          legacy_drops.monsterDropDefinitions,
        ),
        isTrue,
      );
      expect(
        identical(
          skills.monsterSkillDefinitions,
          legacy_skills.monsterSkillDefinitions,
        ),
        isTrue,
      );
      final base = catalog.defaultMonsterBookEntries.first;
      final custom = base.copyWith(
        nameIt: 'Personalizzazione conservata',
        dropIds: [...base.dropIds, 'custom_saved_drop'],
      );
      catalog.configureMonsterBookEntries(customEntries: [custom]);
      final fromOldPath = legacy.monsterBookEntryById(base.id)!;
      expect(
        identical(fromOldPath, catalog.monsterBookEntryById(base.id)),
        isTrue,
      );
      expect(fromOldPath.nameIt, 'Personalizzazione conservata');
      final reloaded = legacy.MonsterBookEntry.fromJson(fromOldPath.toJson());
      legacy.configureMonsterBookEntries(customEntries: [reloaded]);
      expect(
        catalog.monsterBookEntryById(base.id)!.dropIds,
        contains('custom_saved_drop'),
      );
      expect(
        catalog.monsterBookEntryById(base.id)!.toJson(),
        reloaded.toJson(),
      );
    },
  );

  test('shared seeds and Oculus keep one type and rules definition', () {
    expect(identical(seeds.heroMonsters, hero.heroMonsters), isTrue);
    expect(
      identical(seeds.heroMonsterTechniques, hero.heroMonsterTechniques),
      isTrue,
    );
    expect(oculus.EntityKind.monster, legacy_oculus.EntityKind.monster);
    for (var level = 0; level <= 12; level++) {
      expect(
        oculus.oculusPowerDieForTitleLevel(level),
        legacy_oculus.oculusPowerDieForTitleLevel(level),
      );
    }
  });

  test('canonical catalogue has no dependency on either minigame folder', () {
    final directives = RegExp(r'''(?:import|export|part)\s+['"]([^'"]+)['"]''');
    for (final file in Directory(
      'lib/catalog/monsters',
    ).listSync().whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      for (final match in directives.allMatches(file.readAsStringSync())) {
        final uri = match.group(1)!;
        expect(uri, isNot(contains('oculum_dungeon')), reason: file.path);
        expect(uri, isNot(contains('hero_path/')), reason: file.path);
      }
    }
  });
}
