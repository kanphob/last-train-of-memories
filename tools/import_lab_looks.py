"""Install selected, unchanged VaM texture maps into the local Character Lab."""

import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
from zipfile import ZipFile


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / 'assets/characters/lab_looks/local'
PACKS = {
    'riddler_skin': 'Riddler.Skin_2.3.var',
    'alter3go': 'Alter3go.Skin_A1_3.1.var',
    'riddler_eyes': 'Riddler.Eyes.2.var',
    'dasboot': 'DasBoot.Eyeshadow_and_Eyeliner.6.var',
    'vamjfd': 'VAMJFD.FullMouthTexturePack.1.var',
}
SLOTS = {'Diffuse': 'base', 'Normal': 'normal', 'Specular': 'specular', 'Gloss': 'gloss'}
EYE_ROOT = 'Custom/Atom/Person/Textures/Riddler/Eyes/4k'
EYE_VARIANTS = {
    'riddler_amber': ('Amber brown', '8', 'Color'),
    'riddler_ocean': ('Ocean blue', '1', 'Color3'),
    'riddler_teal': ('Deep teal', '1', 'Color1'),
    'riddler_green': ('Leaf green', '1', 'Color10'),
    'riddler_hazel': ('Blue hazel', '1', 'Color4'),
    'riddler_silver': ('Silver with gold center', '1', 'Color11'),
    'riddler_two_tone': ('Teal and amber', '9', 'Color'),
}


class TextureArchive:
    def __init__(self, path, key):
        self.key = key
        self.archive = ZipFile(path)
        self.members = set(self.archive.namelist())
        self.meta = json.loads(self.archive.read('meta.json'))
        self.sources = {}

    def __enter__(self):
        return self

    def __exit__(self, *_exc):
        self.archive.close()

    def entry(self, basename):
        matches = [path for path in self.members if PurePosixPath(path).name == basename]
        if len(matches) != 1:
            raise ValueError(f'Expected one {basename} in {PACKS[self.key]}')
        return matches[0]

    def texture(self, path):
        member = path.removeprefix('SELF:/')
        source = PurePosixPath(member)
        if source.suffix.lower() not in ('.jpg', '.jpeg', '.png') or member.startswith('/'):
            raise ValueError(f'Not a supported local texture: {path}')
        data = self.archive.read(member)
        digest = hashlib.sha256(data).hexdigest()
        stem = re.sub('[^a-z0-9]+', '_', source.stem.lower()).strip('_')[:22]
        relative = f'maps/{self.key}_{stem}_{digest[:12]}{source.suffix.lower()}'
        destination = OUTPUT / relative
        if not destination.is_file() or hashlib.sha256(destination.read_bytes()).hexdigest() != digest:
            destination.write_bytes(data)
        self.sources[relative] = member
        return relative

    def record(self, look_id, label, groups):
        return {'id': look_id, 'label': label, 'groups': groups}


def read_skin(source, preset, look_id, label):
    data = json.loads(source.archive.read(source.entry(preset)))
    # Read only appearance map references. Other storables and dependencies are unused.
    urls = {key: value for storable in data['storables'] for key, value in storable.items()
            if key.endswith('Url') and isinstance(value, str) and value.startswith('SELF:/')}
    groups = {}
    for region in ('face', 'torso', 'limbs'):
        groups[region] = {shader_slot: source.texture(urls[region + kind + 'Url'])
                          for kind, shader_slot in SLOTS.items() if region + kind + 'Url' in urls}
        if 'base' not in groups[region]:
            raise ValueError(f'Missing {region} diffuse in {preset}')
    if 'faceDecalUrl' in urls:
        groups['face']['makeup'] = source.texture(urls['faceDecalUrl'])
    return source.record(look_id, label, groups)


def read_eyes(source):
    choices = []
    for look_id, (label, folder, color) in EYE_VARIANTS.items():
        groups = {}
        for group, subfolder, diffuse in [('iris', folder, color), ('sclera', 'Sclera', 'Color')]:
            names = {'base': diffuse, 'normal': 'Normal', 'specular': 'Specular', 'gloss': 'Gloss'}
            groups[group] = {slot: source.texture(f'{EYE_ROOT}/{subfolder}/{name}.png')
                             for slot, name in names.items() if f'{EYE_ROOT}/{subfolder}/{name}.png' in source.members}
            if 'base' not in groups[group]:
                raise ValueError(f'Missing {group} color for {label}')
        choices.append(source.record(look_id, f'Riddler · {label}', groups))
    for folder in range(1, 8):
        choices.append(source.record(f'riddler_gray_{folder}', f'Riddler · Gray {folder}', {
            'iris': {slot: source.texture(f'{EYE_ROOT}/{folder}/{name}.png')
                     for slot, name in {'base': 'Color', 'normal': 'Normal', 'specular': 'Specular', 'gloss': 'Gloss'}.items()},
            'sclera': choices[0]['groups']['sclera'],
        }))
    return choices


def install(archives):
    (OUTPUT / 'maps').mkdir(parents=True, exist_ok=True)
    (OUTPUT / '.gdignore').touch()
    catalog = {'skin': [], 'eyes': [], 'makeup': [], 'mouth': [], 'sources': {}}
    for key, filename in PACKS.items():
        path = archives / filename
        if not path.is_file():
            print('Skipped missing source:', filename)
            continue
        with TextureArchive(path, key) as source:
            if key == 'riddler_skin':
                catalog['skin'].append(read_skin(source, 'Preset_Skin 2.vap', 'riddler_skin', 'Riddler · Skin 2'))
                catalog['skin'].append(read_skin(source, 'Preset_Skin 2 (Alt Brows).vap', 'riddler_brows', 'Riddler · Alt Brows'))
            elif key == 'alter3go':
                catalog['skin'].append(read_skin(source, 'Preset_[A3] Skin A1.2.vap', 'alter3go', 'Alter3go · A1.2'))
            elif key == 'riddler_eyes':
                catalog['eyes'] = read_eyes(source)
            elif key == 'dasboot':
                for look_id, label, filename_in_pack in [
                    ('soft_black', 'Soft black', 'Eyeshadow - Black dark 00.png'),
                    ('cheek_color', 'Darker eyes and cheeks', 'Darker eyes - cheeks 01.png'),
                    ('blue_shadow', 'Light blue', 'Eyeshadow - Blue light 00.png'),
                ]:
                    groups = {'face': {'makeup': source.texture(source.entry(filename_in_pack))}}
                    catalog['makeup'].append(source.record(look_id, f'DasBoot · {label}', groups))
            elif key == 'vamjfd':
                wanted = {'base': 'decal main', 'normal': 'normal', 'gloss': 'gloss', 'specular': 'spec'}
                maps = {slot: source.texture(source.entry(f'mouth full {suffix}.jpg')) for slot, suffix in wanted.items()}
                catalog['mouth'].append(source.record('vamjfd', 'VAMJFD · Full Mouth', {'mouth': maps}))
            catalog['sources'][filename] = {'creator': source.meta['creatorName'], 'license': source.meta['licenseType'],
                                            'maps': source.sources}
    (OUTPUT / 'catalog.json').write_text(json.dumps(catalog, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print('LAB_LOOKS_IMPORTED', {kind: len(catalog[kind]) for kind in ('skin', 'eyes', 'makeup', 'mouth')})


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--archives', type=Path, default=ROOT / 'assets/library/var/source')
    install(parser.parse_args().archives)
