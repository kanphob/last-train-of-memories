"""Read-only, bounded extraction of user-selected local VaM assets. No plugins run."""
import io, json, struct, zipfile, hashlib, re, shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LIBRARY_VAR_ROOT = ROOT / 'assets/library/var/source'
WORKSPACE_UNIFORM_ROOT = ROOT / 'assets/characters/custom_student'

UNIFORM_CHOSEN = {
    'YameteOuji:Blouse_OL01LS_SE': 'OriginalBlouse',
    'YameteOuji:Blouse_OL01SS_SE': 'OriginalBlouse',
    'YameteOuji:Skirt_Lo01Pl': 'OriginalSkirt',
    'YameteOuji:Shoes_SneakerEgregious': 'OriginalShoes',
    'YameteOuji:Neck_ChokerLaceA2': 'OriginalChoker',
    'YameteOuji:Under_BraLowA': 'OriginalBra',
    'YameteOuji:Under_PantyA': 'OriginalUnderwear',
    'VirtaArtieMitchel:Vampyr_stockings': 'OriginalStockings',
    'YameteOuji:U01_BowA': 'OriginalRibbon',
    'maru01:skirt01m2': 'OriginalSkirt',
    'YameteOuji:Shoes_LoaferA10': 'OriginalShoes',
    'YameteOuji:Under_PantyhoseWaistReinforced': 'OriginalStockings',
    'paledriver:Eyes upper shadow': 'OriginalEyeUpper',
    'paledriver:Eyes side shadow': 'OriginalEyeSide',
    'paledriver:Eyes bottom shadow': 'OriginalEyeBottom',
    'paledriver:Eyes reflection': 'OriginalEyeReflection',
}


class Reader:
    def __init__(self, data):
        self.stream = io.BytesIO(data)

    def read(self, n):
        value = self.stream.read(n)
        if len(value) != n:
            raise ValueError('Truncated VAB')
        return value

    def integer(self):
        return struct.unpack('<i', self.read(4))[0]

    def floats(self, n):
        return struct.unpack('<' + 'f' * n, self.read(4 * n))

    def text(self):
        size = 0
        for shift in range(0, 35, 7):
            byte = self.read(1)[0]
            size |= (byte & 127) << shift
            if byte < 128:
                break
        if size > 100000:
            raise ValueError('Invalid VAB string')
        return self.read(size).decode('utf-8')

    def count(self, maximum=1000000):
        count = self.integer()
        if not 0 <= count <= maximum:
            raise ValueError('Invalid VAB array count')
        return count


def read_clothing(data):
    r = Reader(data)
    assert (r.text(), r.text(), r.text(), r.text()) == ('DynamicStore', '1.0', 'DAZMesh', '1.0')
    identifiers = [r.text() for _ in range(4)]
    positions = [r.floats(3) for _ in range(r.count())]
    materials = [r.text() for _ in range(r.count(1000))]
    count = r.count()

    def polygons():
        result = []
        for _ in range(count):
            mat = r.integer()
            n = r.count(32)
            assert 3 <= n <= 32 and 0 <= mat < len(materials)
            result.append((mat, [r.integer() for _ in range(n)]))
        return result

    faces = polygons()
    uv_faces = polygons()
    uvs = [r.floats(2) for _ in range(r.count())]
    duplicates = [tuple(r.integer() for _ in range(3)) for _ in range(r.count())]
    assert r.text() == 'DAZSkinWrap' and r.text() == '1.0'
    wrap_name = r.text()
    assert r.text() == 'DAZSkinWrapStore' and r.text() == '1.0'
    wrap = [(tuple(r.integer() for _ in range(4)), r.floats(6)) for _ in range(r.count())]
    assert len(wrap) >= len(positions)
    assert all(0 <= v < len(positions) for _, face in faces for v in face)
    assert all(0 <= v < len(uvs) for _, face in uv_faces for v in face)
    return dict(positions=positions, materials=materials, faces=faces, uv_faces=uv_faces, uvs=uvs, wrap=wrap, identifiers=identifiers)


def read_hair(data):
    r = Reader(data)
    assert (r.text(), r.text()) == ('DynamicStore', '1.0')
    assert r.read(1) == b'\x01'
    assert r.text() == 'RuntimeHairGeometryCreator' and r.text() in ['1.0', '1.1']
    scalp = r.text()
    segments = r.count(256)
    segment_length = r.floats(1)[0]
    mask_name = r.text()
    r.read(r.count())
    strands = []
    for _ in range(r.count()):
        index = r.integer()
        points = [r.floats(3) for _ in range(r.count(1000))]
        if len(points) > 1:
            strands.append(points)
    return dict(scalp=scalp, segments=segments, str_len=segment_length, strands=strands)


def resolve_var_archive(vam_root, package):
    package_name = package[:-4] if package.endswith('.var') else package
    candidates = [
        LIBRARY_VAR_ROOT / f'{package_name}.var',
        vam_root / f'{package_name}.var',
        vam_root / 'AddonPackages' / f'{package_name}.var',
    ]
    for path in candidates:
        if path.is_file():
            return path
    if package_name.endswith('.latest'):
        stem = package_name[:-7]
        for directory in [LIBRARY_VAR_ROOT, vam_root, vam_root / 'AddonPackages']:
            if directory.is_dir():
                matches = sorted(directory.glob(f'{stem}.*.var'))
                if matches:
                    return matches[-1]
    return None


def _load_preset_bytes(vam_root, preset_path):
    if ':/' in preset_path:
        pkg, entry = preset_path.split(':/', 1)
        pkg_name = pkg[:-4] if pkg.endswith('.var') else pkg
        archive_path = resolve_var_archive(vam_root, pkg_name)
        if archive_path is None:
            raise FileNotFoundError(f'Missing VAR archive for preset: {preset_path}')
        with zipfile.ZipFile(archive_path) as archive:
            return archive.read(entry), pkg_name
    local = Path(preset_path)
    if not local.is_absolute():
        if (ROOT / local).is_file():
            local = ROOT / local
        else:
            local = vam_root / local
    return local.read_bytes(), None


def _select_person_atom(preset):
    for atom in preset.get('atoms', []):
        if atom.get('type') == 'Person':
            return atom
    return preset['atoms'][0]


def _write_asset(dest, value):
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.is_file() and dest.read_bytes() == value:
        return
    dest.write_bytes(value)


def extract(vam, base, preset_path, self_package=None, use_workspace_uniform=False, uniform_root=None):
    vam, base = Path(vam), Path(base)
    uniform_root = Path(uniform_root) if uniform_root else WORKSPACE_UNIFORM_ROOT
    raw = base / 'vam_source'
    raw.mkdir(parents=True, exist_ok=True)
    (raw / '.gdignore').write_text('')
    textures = base / 'textures'
    textures.mkdir(parents=True, exist_ok=True)
    preset_bytes, detected_pkg = _load_preset_bytes(vam, preset_path)
    if not self_package:
        self_package = detected_pkg
    _write_asset(raw / 'full_preset.json', preset_bytes)
    preset = json.loads(preset_bytes.decode('utf-8-sig'))
    person_atom = _select_person_atom(preset)
    storables = person_atom['storables']
    table = {s['id']: s for s in storables}
    receipts = []
    packages = {}

    fallback_manifest = None
    if (uniform_root / 'vam_source' / 'manifest.json').is_file():
        fallback_manifest = json.loads((uniform_root / 'vam_source' / 'manifest.json').read_text(encoding='utf-8'))

    def get(package, entry, label, dest):
        if package == 'SELF':
            if not self_package:
                raise ValueError(f'SELF reference without active package for {entry}')
            package = self_package
        archive_path = resolve_var_archive(vam, package)
        if archive_path is not None:
            with zipfile.ZipFile(archive_path) as archive:
                value = archive.read(entry)
                metadata = json.loads(archive.read('meta.json'))
            resolved_pkg = archive_path.stem
            packages[resolved_pkg] = {
                'creator': metadata.get('creatorName', ''),
                'license': metadata.get('licenseType', ''),
                'promotional_link': metadata.get('promotionalLink', ''),
            }
            _write_asset(dest, value)
            receipts.append(dict(package=resolved_pkg, entry=entry, file=str(dest.relative_to(base)), sha256=hashlib.sha256(value).hexdigest(), role=label))
            return value
        # Fall back to archived workspace uniform/textures when external clothing VARs are not in library/var.
        if fallback_manifest:
            for rec in fallback_manifest.get('files', []):
                same_package = rec.get('package') == package
                latest_package = package.endswith('.latest') and rec.get('package', '').startswith(package[:-7] + '.')
                if rec.get('entry') == entry and (same_package or latest_package):
                    src = uniform_root / rec['file'].replace('\\', '/')
                    if src.is_file():
                        value = src.read_bytes()
                        _write_asset(dest, value)
                        pkg_key = rec['package']
                        if pkg_key in fallback_manifest.get('packages', {}):
                            packages[pkg_key] = fallback_manifest['packages'][pkg_key]
                        receipts.append(dict(package=pkg_key, entry=rec['entry'], file=str(dest.relative_to(base)), sha256=hashlib.sha256(value).hexdigest(), role=label))
                        return value
        raise FileNotFoundError(f'Missing package {package}.var and no workspace fallback for {entry}')

    skin = table['textures']
    roles = {
        'faceDiffuseUrl': 'face_base.png',
        'faceDecalUrl': 'face_makeup.png',
        'torsoDiffuseUrl': 'torso_base.png',
        'limbsDiffuseUrl': 'limbs_base.png',
        'faceNormalUrl': 'face_normal.png',
        'limbsNormalUrl': 'limbs_normal.png',
        'faceSpecularUrl': 'face_specular.jpg',
        'torsoSpecularUrl': 'torso_specular.jpg',
        'limbsSpecularUrl': 'limbs_specular.png',
        'faceGlossUrl': 'face_gloss.jpg',
        'torsoGlossUrl': 'torso_gloss.jpg',
        'limbsGlossUrl': 'limbs_gloss.png',
    }
    body_maps = {}
    for key, filename in roles.items():
        if not skin.get(key):
            continue
        package, entry = skin[key].split(':/', 1)
        # Godot chooses its image decoder by extension; source normals may be
        # JPEG even when the previous character's map used PNG.
        filename = Path(filename).stem + Path(entry).suffix.lower()
        get(package, entry, key, textures / filename)
        body_maps[key] = 'textures/' + filename
    for s in storables:
        if s['id'] in ['mouth', 'tongue'] and s.get('customTexture_MainTex'):
            package, entry = s['customTexture_MainTex'].split(':/', 1)
            get(package, entry, s['id'], textures / (s['id'] + '.jpg'))
    iris_normal = ''
    if table.get('irises', {}).get('customTexture_BumpMap'):
        package, entry = table['irises']['customTexture_BumpMap'].split(':/', 1)
        get(package, entry, 'iris normal', textures / 'iris_normal.jpg')
        iris_normal = 'textures/iris_normal.jpg'
    elif (uniform_root / 'textures' / 'iris_normal.jpg').is_file():
        value = (uniform_root / 'textures' / 'iris_normal.jpg').read_bytes()
        _write_asset(textures / 'iris_normal.jpg', value)
        iris_normal = 'textures/iris_normal.jpg'
        if fallback_manifest:
            for receipt in fallback_manifest.get('files', []):
                if receipt.get('file', '').replace('\\', '/') == iris_normal:
                    assert receipt['sha256'] == hashlib.sha256(value).hexdigest()
                    receipts.append({**receipt, 'file': iris_normal, 'role': 'shared radial iris normal; configured iris color is independent'})
                    packages[receipt['package']] = fallback_manifest['packages'][receipt['package']]
                    break

    geometry = table['geometry']
    clothes = []
    texture_cache = {}
    if use_workspace_uniform:
        uniform_profile = json.loads((uniform_root / 'material_profile.json').read_text(encoding='utf-8'))
        uniform_manifest = fallback_manifest or {'files': [], 'packages': {}}
        for pkg_name, pkg_meta in uniform_manifest.get('packages', {}).items():
            if pkg_name not in packages and not pkg_name.startswith('Dnaddr.'):
                packages[pkg_name] = pkg_meta
        for label in ['OriginalStockings', 'OriginalShoes', 'OriginalRibbon', 'OriginalBlouse', 'OriginalEyeUpper', 'OriginalEyeSide', 'OriginalEyeBottom', 'OriginalEyeReflection', 'OriginalSkirt']:
            vab_path = uniform_root / 'vam_source' / f'{label}.vab'
            vaj_path = uniform_root / 'vam_source' / f'{label}.vaj'
            binary = vab_path.read_bytes()
            settings = json.loads(vaj_path.read_bytes().decode('utf-8-sig'))
            _write_asset(raw / f'{label}.vab', binary)
            _write_asset(raw / f'{label}.vaj', vaj_path.read_bytes())
            for rec in uniform_manifest.get('files', []):
                if rec.get('role') == label:
                    receipts.append(dict(package=rec['package'], entry=rec['entry'], file=f'vam_source/{label}' + Path(rec['file']).suffix, sha256=hashlib.sha256(Path(uniform_root / rec['file'].replace("\\", "/")).read_bytes()).hexdigest(), role=label))
            mesh = read_clothing(binary)
            material_settings = []
            for material in mesh['materials']:
                mat_key = f'{label}_{material}'
                rec_prof = uniform_profile['materials'][mat_key]
                merged = dict(rec_prof['settings'])
                merged['maps'] = dict(rec_prof['maps'])
                for role, rel in merged['maps'].items():
                    src_img = uniform_root / rel
                    dst_img = base / rel
                    data = src_img.read_bytes()
                    _write_asset(dst_img, data)
                    merged['local_' + role] = str(dst_img)
                    receipts.append(dict(package='workspace_uniform', entry=rel, file=rel, sha256=hashlib.sha256(data).hexdigest(), role=f'{label} {role}'))
                material_settings.append(merged)
            clothes.append(dict(label=label, mesh=mesh, materials=material_settings))
    else:
        for item in geometry['clothing']:
            if item.get('internalId') not in UNIFORM_CHOSEN or item.get('enabled') != 'true':
                continue
            label = UNIFORM_CHOSEN[item['internalId']]
            package, entry = item['id'].split(':/', 1)
            stem = entry[:-4]
            binary = get(package, stem + '.vab', label, raw / (label + '.vab'))
            settings = json.loads(get(package, stem + '.vaj', label, raw / (label + '.vaj')))
            mesh = read_clothing(binary)
            material_settings = []
            for material in mesh['materials']:
                options = [s for s in settings['storables'] if 'Material' in s['id'] and any(k.startswith('customTexture') for k in s)]
                default = next((s for s in options if s['id'].endswith('Material' + material)), None)
                if default is None:
                    default = next((s for s in options if s['id'].endswith('MaterialCombined')), None)
                if default is None and len(options) == 1:
                    default = options[0]
                if default is None:
                    raise ValueError('Unresolved material settings: ' + label + ' / ' + material)
                overrides = next((s for s in storables if s['id'] == default.get('id')), {})
                merged = {**default, **overrides}
                merged['maps'] = {}
                for prop, role in [('customTexture_MainTex', 'diffuse'), ('customTexture_BumpMap', 'normal'), ('customTexture_SpecTex', 'specular'), ('customTexture_GlossTex', 'gloss'), ('customTexture_AlphaTex', 'alpha'), ('customTexture_DecalTex', 'decal')]:
                    filename = merged.get(prop, '')
                    if not filename:
                        continue
                    if ':/' in filename:
                        texture_package, texture_entry = filename.split(':/', 1)
                        if texture_package == 'SELF':
                            texture_package = package
                    else:
                        texture_package, texture_entry = package, str(Path(entry).parent / filename).replace('\\', '/')
                    key = (texture_package, texture_entry)
                    if key in texture_cache:
                        destination = texture_cache[key]
                    else:
                        safe = re.sub(r'[^a-zA-Z0-9_.-]', '_', material)
                        destination = textures / (label + '_' + safe + '_' + role + Path(filename).suffix)
                        get(texture_package, texture_entry, label + ' ' + role, destination)
                        texture_cache[key] = destination
                    merged['maps'][role] = 'textures/' + destination.name
                    merged['local_' + role] = str(destination)
                material_settings.append(merged)
            clothes.append(dict(label=label, mesh=mesh, materials=material_settings))

    hair = []
    for index, item in enumerate(geometry['hair']):
        if item.get('enabled') != 'true':
            continue
        package, entry = item['id'].split(':/', 1)
        label = 'HairGuide_' + str(index)
        binary = get(package, entry[:-4] + '.vab', label, raw / (label + '.vab'))
        defaults = json.loads(get(package, entry[:-4] + '.vaj', label, raw / (label + '.vaj')))
        sim_id = item['internalId'] + 'Sim'
        settings = {**next((s for s in defaults['storables'] if s['id'] == sim_id), {}), **table.get(sim_id, {})}
        parsed = read_hair(binary)
        if parsed['scalp'] == 'PantyRegionScalp' or not parsed['strands']:
            continue
        hair.append({'label': label, 'source_id': item['internalId'], 'settings': settings, **parsed})

    profile = {
        'preset': preset_path,
        'body_maps': body_maps,
        'iris_normal': iris_normal,
        'body_settings': {key: table[key] for key in ['skin', 'irises', 'sclera', 'mouth', 'tongue', 'FemaleEyelashes'] if key in table},
        'materials': {c['label'] + '_' + name: {'maps': settings['maps'], 'settings': {k: v for k, v in settings.items() if k not in ['maps'] and not k.startswith('local_')}} for c in clothes for name, settings in zip(c['mesh']['materials'], c['materials'])},
        'hair_settings': {h['source_id']: h['settings'] for h in hair},
        'morphs': geometry['morphs'],
    }
    (base / 'material_profile.json').write_text(json.dumps(profile, indent=2, ensure_ascii=False), encoding='utf-8')
    manifest = {
        'preset': preset_path,
        'preset_sha256': hashlib.sha256(preset_bytes).hexdigest(),
        'packages': packages,
        'files': receipts,
        'scope': 'selected clothing including underlayers, stockings, eye overlays, skin/makeup/PBR maps and groom data from VAR/preset; no plugin code or physics executed',
    }
    (raw / 'manifest.json').write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding='utf-8')
    return {'clothes': clothes, 'hair': hair}
