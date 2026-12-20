"""Read-only validation. Never removes duplicates or downloads missing assets."""
import argparse
from collections import defaultdict
import hashlib
import re
from pathlib import Path
import subprocess
import sys

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('--all',action='store_true',help='Require the full historical manifest too')
args = parser.parse_args()
audio = 'blade force beam bolt magic area volley open eye clone summon rebirth heal boon curse shift counter dodge parry resist miss shield ward shatter break hit turn eiva rame ombra assedio'.split()
audio += ['finish_cut', 'finish_crush', 'finish_pierce', 'finish_ash', 'finish_fade','finish_frost','finish_lightning']
registry = (root / 'lib/widgets/oculum_element_theme_registry.dart').read_text(encoding='utf-8')
packs = registry.split('const oculumElementThemePackIds =', 1)[1].split('};', 1)[0]
ids = re.findall(r"'([a-z0-9_]+)'\s*:", packs)
if not ids:
    raise SystemExit('Registro elementi mancante')
audio += [f'el_{key}' for key in [*ids, 'fango']]
images = ['eiva','squaletto'] + [f'eiva_{n}' for n in range(8)]
assets = root / 'assets/fight'
groups = defaultdict(list)
total = 0
errors = []
for name in [f'{t}.mp3' for t in audio]+[f'{t}.webp' for t in images]:
    file = assets / name
    if not file.is_file() or file.is_symlink() or not file.stat().st_size:
        errors.append(name)
        continue
    groups[hashlib.sha256(file.read_bytes()).hexdigest()].append(name)
    total += file.stat().st_size
    decoded = subprocess.run(['ffmpeg','-nostdin','-v','error','-xerror','-i',str(file),'-f','null','-'],check=False)
    if decoded.returncode:
        errors.append(name)
for names in groups.values():
    if len(names)>1:
        print('Duplicati',names)
print(f'Fight: {total} byte, {len(groups)} file distinti. Errori: {errors}')
# Only assets registered for the December book. Existing personal artwork,
# earlier editions and other files in the folder stay outside this check.
book = root / 'lib/widgets/oculum_monster_ink_20261220.dart'
book_ids = re.findall(r"^  '([a-z0-9_]+)': \($", book.read_text(encoding='utf-8'), re.M)
expected = {
    f'assets/oculum/home_art_authored/{kind}_{key}_ink_20261220.webp'
    for key in book_ids for kind in ('theme', 'mobile', 'relic')
}
manifest = root / 'docs/rinascita/ILLUSTRAZIONI_20261220.sha256'
lines = manifest.read_text(encoding='ascii').splitlines()
hashes = {line[66:]: line[:64] for line in lines if re.fullmatch(r'[0-9a-f]{64}  [a-z0-9_/.]+', line)}
if (not book_ids or len(set(book_ids)) != len(book_ids)
        or len(lines) != len(hashes) or set(hashes) != expected
        or len(set(hashes.values())) != len(expected)):
    errors.append('Registro delle illustrazioni di dicembre incompleto o duplicato')
book_total = 0
for name in sorted(expected):
    file = root / name
    if not file.is_file() or file.is_symlink() or hashlib.sha256(file.read_bytes()).hexdigest() != hashes.get(name):
        errors.append(name)
        continue
    book_total += file.stat().st_size
    decoded = subprocess.run(
        ['ffmpeg', '-nostdin', '-v', 'error', '-xerror', '-i', str(file), '-f', 'null', '-'],
        check=False,
    )
    if decoded.returncode:
        errors.append(name)
print(f'Bestiario dicembre: {book_total} byte, {len(expected)} immagini previste.')
if errors:
    print('Verifica risorse fallita', errors, file=sys.stderr)
if args.all and subprocess.call([sys.executable,'cloud/prepare.py','--check'],cwd=root):
    errors.append('manifest')
sys.exit(bool(errors))
