"""Index the local AddonPackages library without executing its scripts."""

import argparse
from collections import Counter
import json
from pathlib import Path, PurePosixPath
from zipfile import ZipFile


ROOT = Path(__file__).resolve().parents[1]
IMAGE_TYPES = {'.png', '.jpg', '.jpeg', '.webp', '.hdr', '.exr'}


def index(source):
    records = []
    for path in sorted(source.glob('*.var')):
        row = {'name': path.name, 'bytes': path.stat().st_size}
        try:
            with ZipFile(path) as archive:
                try:
                    meta = json.loads(archive.read('meta.json'))
                except (ValueError, KeyError):
                    meta = {}
                names = [item.filename for item in archive.infolist() if not item.is_dir()]
                row.update(creator=meta.get('creatorName', path.name.split('.')[0]), license=meta.get('licenseType', 'Unspecified'))
                row['images'] = [n for n in names if PurePosixPath(n).suffix.lower() in IMAGE_TYPES and '/textures/' in n.lower()]
                row['bundles'] = sum(PurePosixPath(n).suffix.lower() in {'.assetbundle', '.unity3d'} for n in names)
                row['hair'] = sum(n.endswith('.vab') and '/hair/' in n.lower() for n in names)
                row['clothes'] = sum(n.endswith('.vab') and '/clothing/' in n.lower() for n in names)
                row['morphs'] = sum(n.endswith('.vmi') for n in names)
                row['scripts'] = sum(PurePosixPath(n).suffix.lower() in {'.cs', '.dll', '.cslist'} for n in names)
                row['kind'] = ('Scene' if row['bundles'] else 'Hair' if row['hair'] else 'Clothes' if row['clothes']
                               else 'Morphs' if row['morphs'] else 'Textures' if row['images'] else 'Plugin' if row['scripts'] else 'Presets')
        except (OSError, ValueError) as error:
            row.update(kind='Unreadable', images=[], error=str(error))
        records.append(row)
    result = {'source': str(source.resolve()), 'packages': records}
    target = ROOT / 'assets/library/var/addonpackages_catalog.json'
    target.write_text(json.dumps(result, ensure_ascii=False, indent=2)+'\n', encoding='utf-8')
    print('ADDONPACKAGES_INDEXED', len(records), dict(Counter(row['kind'] for row in records)))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, default=Path('C:/Users/User/Downloads/VaM_Updater (1)/AddonPackages'))
    index(parser.parse_args().source)
