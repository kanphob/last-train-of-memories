"""Convert static Unity prefab geometry and materials from a local VAR to GLB.

Offline dependency, installed with user approval under .tools/unitypy.
"""

import argparse
import io
import json
from pathlib import Path
import re
import struct
import sys
from zipfile import ZipFile

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / '.tools/unitypy'))
import UnityPy
from UnityPy.helpers.MeshHelper import MeshHandler

OUTPUT = ROOT / 'assets/world/addon_library/local'


class PrefabExporter:
    def __init__(self, environment):
        self.objects = {obj.path_id: obj for obj in environment.objects}
        self.document = {'asset': {'version': '2.0', 'generator': 'Last Train UnityPy static prefab converter'},
                         'buffers': [{'byteLength': 0}], 'bufferViews': [], 'accessors': [],
                         'meshes': [], 'materials': [], 'textures': [], 'images': [], 'nodes': [],
                         'samplers': [{'magFilter': 9729, 'minFilter': 9987, 'wrapS': 10497, 'wrapT': 10497}]}
        self.data = bytearray()
        self.materials = {}
        self.textures = {}
        self.meshes = {}
        self.gameobjects = {}
        self.transforms = {}
        self.transform_for_go = {}
        for obj in environment.objects:
            if obj.type.name == 'Transform':
                record = obj.read_typetree()
                self.transforms[obj.path_id] = record
                self.transform_for_go[record['m_GameObject']['m_PathID']] = obj.path_id
            elif obj.type.name == 'GameObject':
                self.gameobjects[obj.path_id] = obj.read_typetree()

    def add_view(self, data):
        self.data.extend(bytes((-len(self.data)) % 4))
        index = len(self.document['bufferViews'])
        self.document['bufferViews'].append({'buffer': 0, 'byteOffset': len(self.data), 'byteLength': len(data)})
        self.data.extend(data)
        return index

    def accessor(self, values, component, kind, bounds=False):
        values = np.asarray(values, dtype='<u4' if component == 5125 else '<f4')
        entry = {'bufferView': self.add_view(values.tobytes()), 'componentType': component,
                 'count': len(values), 'type': kind}
        if bounds:
            entry.update(min=values.min(axis=0).tolist(), max=values.max(axis=0).tolist())
        index = len(self.document['accessors'])
        self.document['accessors'].append(entry)
        return index

    def texture(self, pointer):
        id = pointer['m_PathID']
        if not id or id not in self.objects:
            return None
        if id not in self.textures:
            source = self.objects[id].read()
            if self.objects[id].type.name != 'Texture2D':
                return None
            image = source.image
            # Decode source texture into a portable, bounded PNG for the engine.
            image.thumbnail((2048, 2048))
            buffer = io.BytesIO()
            image.save(buffer, format='PNG')
            image_id = len(self.document['images'])
            self.document['images'].append({'bufferView': self.add_view(buffer.getvalue()), 'mimeType': 'image/png', 'name': source.m_Name})
            self.textures[id] = len(self.document['textures'])
            self.document['textures'].append({'source': image_id, 'sampler': 0})
        return self.textures[id]

    def material(self, pointer):
        id = pointer['m_PathID']
        if id not in self.objects:
            return None
        if id in self.materials:
            return self.materials[id]
        source = self.objects[id].read_typetree()
        properties = source['m_SavedProperties']
        floats = dict(properties.get('m_Floats', []))
        colors = dict(properties.get('m_Colors', []))
        images = dict(properties.get('m_TexEnvs', []))
        color = colors.get('_Color', {'r': 1., 'g': 1., 'b': 1., 'a': 1.})
        pbr = {'baseColorFactor': [color.get(c, 1.) for c in 'rgba'],
               'roughnessFactor': max(.35, 1-floats.get('_Glossiness', .3)),
               'metallicFactor': max(0, min(.85, floats.get('_Metallic', 0)))}
        result = {'name': source['m_Name'], 'pbrMetallicRoughness': pbr, 'doubleSided': True}
        main = images.get('_MainTex', images.get('_BaseMap'))
        if main:
            texture = self.texture(main['m_Texture'])
            if texture is not None:
                tex = {'index': texture}
                scale = main.get('m_Scale', {'x': 1, 'y': 1})
                offset = main.get('m_Offset', {'x': 0, 'y': 0})
                if scale != {'x': 1., 'y': 1.} or offset != {'x': 0., 'y': 0.}:
                    tex['extensions'] = {'KHR_texture_transform': {'scale': [scale['x'], scale['y']], 'offset': [offset['x'], 1-scale['y']-offset['y']]}}
                    self.document['extensionsUsed'] = ['KHR_texture_transform']
                pbr['baseColorTexture'] = tex
        # Transparent/glass source materials keep their explicit blend mode.
        mode = floats.get('_Mode', 0)
        if mode == 1:
            result.update(alphaMode='MASK', alphaCutoff=floats.get('_Cutoff', .5))
        elif mode >= 2 or color.get('a', 1) < .95:
            result['alphaMode'] = 'BLEND'
        normal = images.get('_BumpMap')
        if normal:
            normal_id = self.texture(normal['m_Texture'])
            if normal_id is not None:
                result['normalTexture'] = {'index': normal_id, 'scale': min(.35, floats.get('_BumpScale', .3))}
        self.materials[id] = len(self.document['materials'])
        self.document['materials'].append(result)
        return self.materials[id]

    def mesh(self, filter, renderer):
        mesh_id = filter['m_Mesh']['m_PathID']
        material_ids = tuple(item['m_PathID'] for item in renderer.get('m_Materials', []))
        key = (mesh_id, material_ids)
        if key in self.meshes:
            return self.meshes[key]
        if mesh_id not in self.objects:
            return None
        source = self.objects[mesh_id].read()
        geometry = MeshHandler(source)
        geometry.process()
        if not geometry.m_Vertices:
            return None
        vertices = np.array(geometry.m_Vertices, dtype='<f4')[:, :3] * [-1, 1, 1]
        attributes = {'POSITION': self.accessor(vertices, 5126, 'VEC3', bounds=True)}
        if geometry.m_Normals:
            attributes['NORMAL'] = self.accessor(np.array(geometry.m_Normals)[:, :3] * [-1, 1, 1], 5126, 'VEC3')
        if geometry.m_UV0:
            uv = np.array(geometry.m_UV0)[:, :2]
            uv[:, 1] = 1-uv[:, 1]
            attributes['TEXCOORD_0'] = self.accessor(uv, 5126, 'VEC2')
        parts = []
        for index, triangles in enumerate(geometry.get_triangles()):
            if not triangles:
                continue
            part = {'attributes': attributes, 'indices': self.accessor(np.array(triangles)[:, ::-1].reshape(-1), 5125, 'SCALAR')}
            materials = renderer.get('m_Materials', [])
            if materials:
                material = self.material(materials[min(index, len(materials)-1)])
                if material is not None:
                    part['material'] = material
            parts.append(part)
        self.meshes[key] = len(self.document['meshes'])
        self.document['meshes'].append({'name': source.m_Name, 'primitives': parts})
        return self.meshes[key]

    def descendants(self, id):
        return 1+sum(self.descendants(p['m_PathID']) for p in self.transforms[id]['m_Children'])

    def node(self, id):
        transform = self.transforms[id]
        gameobject = self.gameobjects[transform['m_GameObject']['m_PathID']]
        pos, q = transform['m_LocalPosition'], transform['m_LocalRotation']
        scale = transform['m_LocalScale']
        node = {'name': gameobject['m_Name'], 'translation': [-pos['x'], pos['y'], pos['z']],
                'rotation': [q['x'], -q['y'], -q['z'], q['w']], 'scale': [scale[k] for k in 'xyz']}
        if gameobject.get('m_IsActive', True):
            components = {}
            for item in gameobject['m_Component']:
                object = self.objects.get(item['component']['m_PathID'])
                if object and object.type.name in ('MeshFilter', 'MeshRenderer'):
                    components[object.type.name] = object.read_typetree()
            if 'MeshFilter' in components and 'MeshRenderer' in components and components['MeshRenderer'].get('m_Enabled', True):
                mesh = self.mesh(components['MeshFilter'], components['MeshRenderer'])
                if mesh is not None:
                    node['mesh'] = mesh
        index = len(self.document['nodes'])
        self.document['nodes'].append(node)
        children = [self.node(p['m_PathID']) for p in transform['m_Children'] if self.gameobjects[self.transforms[p['m_PathID']]['m_GameObject']['m_PathID']].get('m_IsActive', True)]
        if children:
            node['children'] = children
        return index

    def save(self, path):
        roots = [id for id, transform in self.transforms.items() if transform['m_Father']['m_PathID'] == 0]
        root = max(roots, key=self.descendants)
        node = self.node(root)
        self.document.update(scenes=[{'nodes': [node]}], scene=0)
        self.document['buffers'][0]['byteLength'] = len(self.data)
        header = json.dumps(self.document, separators=(',', ':'), allow_nan=False).encode()
        header += b' ' * ((-len(header)) % 4)
        self.data.extend(bytes((-len(self.data)) % 4))
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(struct.pack('<III', 0x46546C67, 2, 28+len(header)+len(self.data))
                         + struct.pack('<II', len(header), 0x4E4F534A) + header
                         + struct.pack('<II', len(self.data), 0x004E4942) + self.data)
        return {'file': path.name, 'meshes': len(self.document['meshes']), 'materials': len(self.materials),
                'textures': len(self.textures), 'nodes': len(self.document['nodes'])}


def convert(path, id):
    with ZipFile(path) as archive:
        bundle = next(n for n in archive.namelist() if n.endswith('.assetbundle'))
        meta = json.loads(archive.read('meta.json'))
        environment = UnityPy.load(archive.read(bundle))
        result = PrefabExporter(environment).save(OUTPUT/(id+'.glb'))
        result.update(id=id, package=path.name, creator=meta.get('creatorName'), license=meta.get('licenseType'))
        print('CONVERTED_ENVIRONMENT', json.dumps(result), flush=True)
        return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('package', type=Path)
    parser.add_argument('--id', required=True)
    args = parser.parse_args()
    if re.fullmatch(r'[a-z0-9_]+', args.id) is None:
        parser.error('--id must contain lowercase letters, numbers or underscores')
    OUTPUT.mkdir(parents=True, exist_ok=True)
    (OUTPUT/'.gdignore').touch()
    record = convert(args.package, args.id)
    manifest = OUTPUT/'scenes.json'
    previous = json.loads(manifest.read_text()) if manifest.is_file() else []
    previous = [x for x in previous if x['id'] != args.id] + [record]
    manifest.write_text(json.dumps(previous, indent=2, ensure_ascii=False)+'\n', encoding='utf-8')
