"""Exercise catalogue paths without running inventory/gallery publication."""
import ast
from pathlib import Path
import re
import tempfile
import unittest

from scripts.artwork_catalogue_visibility import (
    catalogue_source_directory,
    is_retired,
    retirement_rules,
)
from scripts.integrate_gallery_votes_20261118_1205 import catalogue_alias_path


REPOSITORY = Path(__file__).resolve().parents[2]
FIXTURES = REPOSITORY / 'build/rinascita-catalogo-20261210/python-fixtures'
SHARED = Path('lib/catalog/monsters')
HISTORICAL = Path('lib/pages/oculum_dungeon')


class SharedCataloguePathsTest(unittest.TestCase):
    def setUp(self):
        FIXTURES.mkdir(parents=True, exist_ok=True)
        self.temp = self.enterContext(tempfile.TemporaryDirectory(
            prefix='catalogue-paths-', dir=FIXTURES))
        self.root = Path(self.temp)
        self.assertTrue(self.root.resolve().is_relative_to(FIXTURES.resolve()))

    def write(self, relative, text):
        target = self.root / relative
        self.assertTrue(target.resolve().is_relative_to(self.root.resolve()))
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(text, encoding='utf-8')
        return target

    def catalogue(self, relative, family):
        self.write(relative / 'monster_book.dart', f"""
const _retiredExactMonsterIds = <String>{{'{family}_variante_errante'}};
bool oculumIsRetiredMonsterId(String id) =>
    _retiredExactMonsterIds.contains(id.trim()) ||
    const {{'{family}_hidden'}}.contains(id.split('_variante_').first);
final example = {{'id': 'example'}};
""")
        self.write(relative / 'weak_horror_monsters.dart', "// family fixture\nid: 'mastino',\n")
        self.write(relative / 'monster_name_aliases.dart', f"// {family} aliases\n")
        return self.root / relative

    def inventory_source_location(self):
        # Execute only the production source-index assignments and resolver.
        # Importing/running the inventory itself would touch real report paths.
        script = REPOSITORY / 'scripts/build_creature_art_inventory.py'
        tree = ast.parse(script.read_text(encoding='utf-8'))
        nodes = []
        for node in tree.body:
            if isinstance(node, ast.Assign) and any(
                isinstance(target, ast.Name) and target.id in {'catalogue_directory', 'sources'}
                for target in node.targets
            ):
                nodes.append(node)
            if isinstance(node, ast.FunctionDef) and node.name == 'source_location':
                nodes.append(node)
        self.assertEqual(len(nodes), 3)
        env = {'ROOT': self.root, 'catalogue_source_directory': catalogue_source_directory, 're': re}
        exec(compile(ast.Module(body=nodes, type_ignores=[]), str(script), 'exec'), env)
        return env['source_location']

    def test_retirement_prefers_shared_source_over_legacy_export_shim(self):
        self.write(HISTORICAL / 'monster_book.dart', "export '../../catalog/monsters/monster_book.dart';\n")
        shared = self.catalogue(SHARED, 'shared')
        self.assertEqual(catalogue_source_directory(self.root), shared)
        families, exact = retirement_rules(self.root)
        self.assertEqual(families, {'shared_hidden'})
        self.assertEqual(exact, {'shared_variante_errante'})
        self.assertTrue(is_retired('shared_variante_errante', families, exact))
        self.assertFalse(is_retired('shared', families, exact))
        self.assertFalse(is_retired('shared_variante_personale', families, exact))

    def test_historical_checkout_retains_legacy_retirement_rules(self):
        historical = self.catalogue(HISTORICAL, 'legacy')
        self.assertEqual(catalogue_source_directory(self.root), historical)
        families, exact = retirement_rules(self.root)
        self.assertEqual(families, {'legacy_hidden'})
        self.assertEqual(exact, {'legacy_variante_errante'})
        self.assertTrue(is_retired('legacy_hidden_variante_veterana', families, exact))
        self.assertFalse(is_retired('legacy_variante_veterana', families, exact))

    def test_empty_shared_directory_does_not_mask_a_historical_catalogue(self):
        historical = self.catalogue(HISTORICAL, 'legacy')
        (self.root / SHARED).mkdir(parents=True)
        self.assertEqual(catalogue_source_directory(self.root), historical)

    def test_inventory_indexes_shared_family_and_generated_locations(self):
        self.catalogue(HISTORICAL, 'legacy')
        self.catalogue(SHARED, 'shared')
        locate = self.inventory_source_location()
        self.assertEqual(locate('weak_horror_mastino_variante_veterana'),
                         'lib/catalog/monsters/weak_horror_monsters.dart:2')
        self.assertTrue(locate('example').startswith('lib/catalog/monsters/monster_book.dart:'))
        self.assertEqual(locate('generated_missing'),
                         'lib/catalog/monsters/monster_book.dart:_generatedMonsterEntry / funzione generatrice della famiglia')

    def test_inventory_retains_historical_source_locations(self):
        self.catalogue(HISTORICAL, 'legacy')
        locate = self.inventory_source_location()
        self.assertEqual(locate('weak_horror_mastino'),
                         'lib/pages/oculum_dungeon/weak_horror_monsters.dart:2')
        self.assertTrue(locate('generated_missing').startswith('lib/pages/oculum_dungeon/monster_book.dart:'))

    def test_alias_integration_uses_shared_source_and_historical_fallback(self):
        historical = self.catalogue(HISTORICAL, 'legacy')
        self.assertEqual(catalogue_alias_path(self.root), historical / 'monster_name_aliases.dart')
        shared = self.catalogue(SHARED, 'shared')
        self.assertEqual(catalogue_alias_path(self.root), shared / 'monster_name_aliases.dart')
        self.assertEqual(catalogue_alias_path(self.root).read_text(encoding='utf-8'), '// shared aliases\n')


if __name__ == '__main__':
    unittest.main()
