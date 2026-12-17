"""Convert selected VaM morph deltas and CutePosePack skeleton poses offline."""

import argparse
import json
import math
from pathlib import Path
import re
import struct
from zipfile import ZipFile

import numpy as np


ROOT = Path(__file__).resolve().parents[1]
ARCHIVE = ROOT / 'assets/library/var/source'
OUTPUT = ROOT / 'assets/animations/vam_performance'
PACKS = {
    'promo': 'AshAuryn.AshAuryn_2022_expressions_promo_pack.5',
    'smiles': 'AshAuryn.AshAuryn_2022_Expressions_Pack_2_Big_Smiles.4',
    'creator': "AshAuryn.AshAuryn's_Creator_Tools_Smiles_Pack.4",
    'mouth': "AshAuryn.AshAuryn's_174_Asymmetry_Morphs_for_Mouth.3",
    'assorted': "AshAuryn.AshAuryn's_Assorted_Expression_Pack_with_75_Morphs.8",
    'assorted2': 'AshAuryn.Assorted_Expressions_Pack_2.5',
    'worried': "AshAuryn.AshAuryn's_2022_Expression_Pack_3_Nauseous.3",
    'eyes': 'AshAuryn.AshAuryn_Sexpressions_2_Point_0.5',
    'breathing': 'AshAuryn.MacGruber_Life13_Modified_Breathing_Driver.6',
    'poses': 'Luminestrial.CutePosePack.3',
}
EXPRESSIONS = {
    'annoyed': ('assorted2', 'AA Annoyed 2'),
    'sad': ('assorted2', 'AA Sad 3'),
    'suspicious': ('assorted', 'AA Suspicious'),
    'gentle_smile': ('promo', '2022 Smile Subtle'),
    'angry': ('promo', '2022 Anger 1 Redone'),
    'curious': ('assorted2', 'AA Curious 3'),
    'surprised': ('smiles', '2022 Happy Surprise'),
    'worried': ('worried', '2022 Worried'),
    'smile_left': ('creator', 'Smile 1 L'),
    'lips_close_left': ('mouth', 'Lips Close L'),
    'eyes_closed': ('eyes', 'Eyes Closed 2 Calm'),
    'hurt': ('promo', '2022 Pain 1 Redone'),
}
# Order is parent before child. VaM has an extra pelvis parent for the thighs.
JOINTS = {
    'hip': ('hips', None), 'pelvis': (None, 'hip'),
    'abdomen': ('spine', 'hip'), 'abdomen2': ('chest', 'abdomen'),
    'chest': ('upperChest', 'abdomen2'), 'neck': ('neck', 'chest'), 'head': ('head', 'neck'),
    'lCollar': ('leftShoulder', 'chest'), 'lShldr': ('leftUpperArm', 'lCollar'),
    'lForeArm': ('leftLowerArm', 'lShldr'), 'lHand': ('leftHand', 'lForeArm'),
    'rCollar': ('rightShoulder', 'chest'), 'rShldr': ('rightUpperArm', 'rCollar'),
    'rForeArm': ('rightLowerArm', 'rShldr'), 'rHand': ('rightHand', 'rForeArm'),
    'lThigh': ('leftUpperLeg', 'pelvis'), 'lShin': ('leftLowerLeg', 'lThigh'),
    'lFoot': ('leftFoot', 'lShin'), 'lToe': ('leftToes', 'lFoot'),
    'rThigh': ('rightUpperLeg', 'pelvis'), 'rShin': ('rightLowerLeg', 'rThigh'),
    'rFoot': ('rightFoot', 'rShin'), 'rToe': ('rightToes', 'rFoot'),
}


def package(key):
    return ARCHIVE / (PACKS[key] + '.var')


def female_morph(key, name):
    with ZipFile(package(key)) as archive:
        matches = [path for path in archive.namelist()
                   if '/female/' in path.lower() and Path(path).name == name + '.vmb']
        if len(matches) != 1:
            raise ValueError(f'Expected one female morph {name} in {key}: {matches}')
        path = matches[0]
        binary = archive.read(path)
        info = json.loads(archive.read(path[:-1] + 'i'))
    count = struct.unpack_from('<I', binary)[0]
    assert len(binary) == 4 + count * 16 and count == int(info['numDeltas'])
    records = np.frombuffer(binary, dtype=[('index', '<u4'), ('delta', '<f4', (3,))], offset=4)
    assert len(np.unique(records['index'])) == count and np.isfinite(records['delta']).all()
    return records


def raw_positions(path):
    with path.open(encoding='utf-8-sig') as source:
        points = np.array([list(map(float, line.split()[1:4])) for line in source if line.startswith('v ')])
    assert len(points) == 24928, f'Unexpected VaM OBJ topology in {path}'
    points[:, 1] -= points[:, 1].min()
    return points


def nearest_face_vertices(points, raw):
    face_ids = np.flatnonzero((np.abs(raw[:, 0]) < .100) & (raw[:, 1] > 1.52))
    nearest = np.empty(len(points), dtype=int)
    error = np.empty(len(points))
    for start in range(0, len(points), 128):
        end = start + 128
        distances = ((points[start:end, None, :] - raw[face_ids]) ** 2).sum(axis=2)
        match = distances.argmin(axis=1)
        nearest[start:end] = face_ids[match]
        error[start:end] = np.sqrt(distances.min(axis=1))
    return nearest, error


def patch_model(path, source):
    raw = raw_positions(source)
    content = path.read_bytes()
    json_len = struct.unpack_from('<I', content, 12)[0]
    doc = json.loads(content[20:20 + json_len])
    binary = bytearray(content[28 + json_len:][:doc['buffers'][0]['byteLength']])
    body_node = next(node for node in doc['nodes'] if node.get('name') == 'StudentBody')
    body = doc['meshes'][body_node['mesh']]
    names = body['extras']['targetNames']
    if names != ['Talk', 'Smile', 'Curious', 'Concern']:
        raise ValueError(f'{path} must be the base GLB with four original morphs')

    # These are facial poses only. Ignore controller formulas and any source
    # offsets away from the face. VaM source coordinates reflect X into glTF.
    region = (raw[:, 1] > 1.57) & (raw[:, 2] > -.015) & (np.abs(raw[:, 0]) < .071)
    displacements = {}
    for expression, (pack, name) in EXPRESSIONS.items():
        samples = female_morph(pack, name)
        shifts = np.zeros_like(raw, dtype='<f4')
        idx = samples['index']
        if idx.max() >= len(raw):
            raise ValueError(f'{name} has a different base topology')
        shifts[idx] = samples['delta'] * [-1, 1, 1]
        shifts[~region] = 0.0
        # Bound exceptional displacements so a full Lab slider remains usable.
        lengths = np.linalg.norm(shifts, axis=1)
        shifts *= np.minimum(1.0, .018 / np.maximum(lengths, .000001))[:, None]
        displacements[expression] = shifts

    def add_view(data):
        binary.extend(bytes((-len(binary)) % 4))
        index = len(doc['bufferViews'])
        doc['bufferViews'].append({'buffer': 0, 'byteOffset': len(binary), 'byteLength': len(data)})
        binary.extend(data)
        return index

    changed = dict.fromkeys(EXPRESSIONS, 0)
    for primitive in body['primitives']:
        base = doc['accessors'][primitive['attributes']['POSITION']]
        view = doc['bufferViews'][base['bufferView']]
        count = base['count']
        points = np.ndarray((count, 3), dtype='<f4', buffer=binary,
                            offset=view.get('byteOffset', 0) + base.get('byteOffset', 0),
                            strides=(view.get('byteStride', 12), 4)).copy()
        relevant = np.flatnonzero((points[:, 1] > 1.56) & (np.abs(points[:, 0]) < .075) & (points[:, 2] > -.02))
        lookup, error = nearest_face_vertices(points[relevant], raw)
        if len(error) and np.quantile(error, .95) > .002:
            raise ValueError(f'{path} body vertices do not align with the source OBJ')
        for name in EXPRESSIONS:
            delta = displacements[name][lookup]
            active = (error < .003) & (np.linalg.norm(delta, axis=1) > .000025)
            indices = relevant[active].astype('<u2')
            values = delta[active]
            accessor = {'componentType': 5126, 'type': 'VEC3', 'count': count,
                        'min': [0., 0., 0.], 'max': [0., 0., 0.]}
            if len(indices):
                assert count <= 65535
                accessor['min'] = np.minimum(values.min(axis=0), 0).tolist()
                accessor['max'] = np.maximum(values.max(axis=0), 0).tolist()
                accessor['sparse'] = {'count': len(indices),
                                      'indices': {'bufferView': add_view(indices.tobytes()), 'componentType': 5123},
                                      'values': {'bufferView': add_view(values.tobytes())}}
                changed[name] += len(indices)
            primitive['targets'].append({'POSITION': len(doc['accessors'])})
            doc['accessors'].append(accessor)
    assert min(changed.values()) >= 12, f'Empty or mismatched expression: {changed}'
    names.extend('aa_' + name for name in EXPRESSIONS)
    body.setdefault('weights', [0.0] * 4).extend([0.0] * len(EXPRESSIONS))
    binary.extend(bytes((-len(binary)) % 4))
    doc['buffers'][0]['byteLength'] = len(binary)
    header = json.dumps(doc, separators=(',', ':')).encode()
    header += b' ' * ((-len(header)) % 4)
    path.write_bytes(struct.pack('<III', 0x46546C67, 2, 28 + len(header) + len(binary))
                     + struct.pack('<II', len(header), 0x4E4F534A) + header
                     + struct.pack('<II', len(binary), 0x004E4942) + binary)
    print('VAM_FACE_IMPORTED', path.name, changed)


def quat_mul(a, b):
    a_xyz, b_xyz = a[:3], b[:3]
    xyz = a[3] * b_xyz + b[3] * a_xyz + np.cross(a_xyz, b_xyz)
    return np.r_[xyz, a[3] * b[3] - np.dot(a_xyz, b_xyz)]


def unity_rotation(values):
    x, y, z = map(lambda axis: math.radians(float(values[axis])) * .5, 'xyz')
    qx = np.array([math.sin(x), 0, 0, math.cos(x)])
    qy = np.array([0, math.sin(y), 0, math.cos(y)])
    qz = np.array([0, 0, math.sin(z), math.cos(z)])
    return quat_mul(quat_mul(qy, qx), qz)


def import_poses():
    poses = {}
    with ZipFile(package('poses')) as archive:
        for path in sorted(archive.namelist()):
            match = re.fullmatch(r'Preset_Pose (\d\d[b]?)\.vap', Path(path).name)
            if match is None:
                continue
            record = json.loads(archive.read(path))
            parts = {storable['id']: storable for storable in record['storables']}
            chain = {}
            rotations = {}
            for joint, (target, parent) in JOINTS.items():
                key = 'relativeRootRotation' if joint == 'hip' else 'rotation'
                local = unity_rotation(parts[joint][key])
                chain[joint] = local if parent is None else quat_mul(chain[parent], local)
                if target:
                    rotations[target] = (chain[joint] * [1, -1, -1, 1]).round(6).tolist()
            hip_ratio = float(parts['hip']['rootPosition']['y']) / 1.01
            poses[match[1]] = {'rotations': rotations, 'hip_ratio': round(hip_ratio, 5)}
    assert len(poses) == 82
    OUTPUT.mkdir(parents=True, exist_ok=True)
    (OUTPUT / 'cute_poses.json').write_text(json.dumps(poses, separators=(',', ':')) + '\n', encoding='utf-8')
    print('VAM_POSES_IMPORTED', len(poses))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--model', type=Path, help='Base named GLB to augment')
    parser.add_argument('--obj', type=Path, help='Source OBJ for that model')
    parser.add_argument('--poses', action='store_true', help='Convert pose presets')
    options = parser.parse_args()
    if options.model and options.obj:
        patch_model(options.model, options.obj)
    elif options.model or options.obj:
        parser.error('--model and --obj must be provided together')
    if options.poses:
        import_poses()
