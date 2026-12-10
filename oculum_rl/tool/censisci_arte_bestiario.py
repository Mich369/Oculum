"""Read-only Oculum artwork index; output goes to the caller, not to Oculum."""

import argparse
import json
from collections import Counter, defaultdict
from pathlib import Path, PurePosixPath
import re
import sys


ART = PurePosixPath('assets/oculum/home_art_authored')
EXPORT = PurePosixPath('docs/creature-art-inventory.json')
# These IDs are verified against the live bestiary or the local RL dossier,
# not inferred by choosing the closest filename. Variant prefixes win first.
SOURCES = {
    'aculotide': ('Aculoryx', 'affogato', 'aculotide.dart'),
    'affogato_vortice_delle_arcate': ('Corallriel', 'affogato', 'sunken_realm_reference_families.dart'),
    'affogato_predone_delle_nasse': ('Falxyryn', 'affogato', 'sunken_realm_reference_families.dart'),
    'piovra_succhiasangue': ('Octocruor', 'affogato', 'sunken_realm_reference_families.dart'),
    'affogato_razziatore_delle_fronde_variante_veleno': ('Toxifern', 'affogato', 'sunken_realm_reference_families.dart'),
    'affogato_pesce_scalpellino': ('Pesce scalpellino', 'affogato', 'sunken_realm_reference_families.dart'),
    'eiva_razza_cisterne': ('Razza delle Cisterne', 'affogato', 'sunken_realm_monsters.dart'),
    'habitat_postea_ragno_saldatore': ('Ragno Saldatore', 'postea', 'planar_monsters.dart'),
    'fayrek': ('Fayrek', 'mezzano', 'OCULUM_REGOLE_CONFERMATE.md'),
    'orea_gambio': ('Gambio', 'orea', 'OCULUM_REGOLE_CONFERMATE.md'),
    'golem_carne': ('Golem di Carne', 'abissi_carne', 'CREATURE-CANONICHE-20261129.json'),
}
REVISION = re.compile(r'_(?:canon|ink)_\d{8}(?:_|$)', re.I)


def art_index(original):
    """Match an exported exact path first, then documented live families.

    Other portraits remain searchable candidates: a matching stem alone
    must not grant a canonical identity or permission to enter a runtime pool.
    """
    with (original / EXPORT).open(encoding='utf-8-sig') as stream:
        inventory = json.load(stream)
    paths = defaultdict(list)
    entries = {}
    for row in inventory['entries']:
        entries[row['id']] = row
        for key in ('themeAsset', 'mobileThemeAsset'):
            if row.get(key):
                paths[str(PurePosixPath(row[key]))].append(row['id'])
    files = []
    groups = defaultdict(list)
    for path in sorted((original / ART).glob('*.webp')):
        rel = path.relative_to(original).as_posix()
        kind, _, stem = path.stem.partition('_')
        if kind == 'relic':
            files.append({'file': rel, 'state': 'relic_not_actor'})
            continue
        if kind not in ('theme', 'creature'):
            files.append({'file': rel, 'state': 'other_not_actor'})
            continue
        stem = REVISION.split(stem)[0]
        ids = sorted(set(paths[rel]))
        source = None
        if len(ids) == 1:
            ident = ids[0]
            source = 'exact_export_path'
        elif len(ids) > 1:
            ident = None
        else:
            # Match the full canonical stem, not another creature's variant.
            ident = stem if stem in SOURCES else None
            if ident is not None:
                source = 'verified_source_family'
        if ident is None:
            files.append({'file': rel, 'candidateStem': stem,
                          'state': 'ambiguous' if ids else 'identity_not_verified',
                          **({'possibleIds': ids} if ids else {})})
            continue
        item = {'file': rel, 'id': ident, 'state': source}
        groups[ident].append(item)
        files.append(item)
    creatures = []
    for ident, assets in sorted(groups.items()):
        row = entries.get(ident, {})
        name, plane, source = SOURCES.get(ident, (None, None, None))
        creatures.append({
            'id': ident, 'name': name or row.get('name'),
            'planes': [plane] if plane else row.get('planes', []),
            'element': row.get('element'), 'classification': row.get('classification', []),
            'boss': row.get('isBoss'), 'miniBoss': row.get('isMiniBoss'),
            'variantOf': row.get('baseId') if row.get('baseId') != ident else None,
            'bestiaryPointer': source or row.get('sourceLocation'),
            'assets': [asset['file'] for asset in assets],
            'directionalAtlasVerified': False,
        })
    return {
        'source': str(original), 'inventoryExport': str(EXPORT),
        'boundary': 'Read-only provenance inventory. An exact file or family match is not approval, animation or a playable encounter.',
        'states': dict(Counter(item['state'] for item in files)),
        'files': files, 'creatures': creatures,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--original', type=Path, required=True)
    parser.add_argument('--summary', action='store_true', help='Print only verified candidate counts')
    args = parser.parse_args()
    result = art_index(args.original.resolve())
    if args.summary:
        result = {'states': result['states'], 'candidateIds': len(result['creatures']),
                  'files': len(result['files'])}
    sys.stdout.reconfigure(encoding='utf-8')
    print(json.dumps(result, ensure_ascii=False, indent=2))


if __name__ == '__main__':
    main()