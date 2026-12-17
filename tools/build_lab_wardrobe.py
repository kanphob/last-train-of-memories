"""Bake local VaM hairstyles and clothing for the two named Godot students."""

import argparse
import colorsys
import json
import math
from pathlib import Path, PurePosixPath
import posixpath
import sys
from zipfile import ZipFile

import bpy
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
from vam_hair_builder import _clip_polygon, _ear_distance, _hairline_distance, _resample
from vam_heroine_assets import read_clothing, read_hair


OUTPUT = ROOT / 'assets/characters/lab_looks/local'
ARCHIVES = ROOT / 'assets/library/var/source'
ACTORS = {
    'custom_student_01': ('custom_student', 'scene03_custom'),
    'custom_student_02': ('imported_student_02', 'imported_student_02'),
}
# Exact preset names or exact source layers. Male versions in a package are not mixed in.
HAIR = {
    'short4': ('ddaamm.hair_short4.3', 'ddaamm · Short 4', 'Preset_short4 black.vap'),
    'short5': ('ddaamm.hair_short5.4', 'ddaamm · Short 5', 'Preset_short5 black.vap'),
    'short6': ('ddaamm.hair_short6.2', 'ddaamm · Short 6', 'Preset_short6 black.vap'),
    'short9': ('ddaamm.short9.2', 'ddaamm · Short 9', 'Preset_style1 brown.vap'),
    'short9_side': ('ddaamm.short9.2', 'ddaamm · Short 9 Side', 'Preset_style2 brown.vap'),
    'short12': ('ddaamm.hair_short12.5', 'ddaamm · Short 12', 'Preset_black.vap'),
    'short15': ('ddaamm.short15.2', 'ddaamm · Short 15', 'Preset_black.vap'),
    'bun_high': ('ddaamm.hair_bun2.2', 'ddaamm · High buns', 'Preset_style1 black.vap'),
    'bun_low': ('ddaamm.hair_bun2.2', 'ddaamm · Low buns', 'Preset_style2 black.vap'),
    'long10': ('ddaamm.hair_long10.5', 'ddaamm · Long 10', ('long 10 base', 'long 10 front', 'long 10 front2', 'long10 scalp')),
    'sidetail': ('Oeshii.Sidetail.1', 'Oeshii · Side tail', ('StailBack', 'StailFront', 'StailTail', 'StailTie')),
    'ramhair07': ('Ramsess.Ram-Hair_07.1', 'Ramsess · Long 07', tuple(f'ramhair_07{x}' for x in 'ABCDEF')),
    'yurufuwa08': ('VaMChan.Yurufuwa_bob_08.1', 'VaMChan · Yurufuwa bob', ('Yurufufa bob 08',)),
}
LASHES = {'at5_1': ('AT5 · Classic', ('Lashes Upper', 'Lashes Lower')),
          'at5_3': ('AT5 · Style 3', ('Lashes 3 Upper', 'Lashes 3 Lower')),
          'at5_7': ('AT5 · Style 7', ('Lashes 7 Upper', 'Lashes 7 Lower'))}
CLOTHES = {
    'blouse': ('YameteOuji.Blouse_002Golf.2', 'YameteOuji · Golf blouse', 'Blouse_002Golf'),
    'skirt': ('Riddler.Striped_Pleated_Skirt.1', 'Riddler · Striped pleated skirt', 'Striped Pleated Skirt'),
    'socks': ('YameteOuji.Socks_005KneeUsagi.1', 'YameteOuji · Knee Usagi socks', 'Socks_005KneeUsagi'),
}


def named_member(archive, name, prefix=None):
    matches = [p for p in archive.namelist() if PurePosixPath(p).name == name
               and (prefix is None or p.startswith(prefix))]
    if len(matches) != 1:
        raise ValueError(f'{archive.filename}: expected one {name}: {matches}')
    return matches[0]


def local_image(archive, reference, entry):
    if not reference:
        return None
    path = (reference.removeprefix('SELF:/') if reference.startswith('SELF:/')
            else posixpath.normpath(posixpath.join(posixpath.dirname(entry), reference)))
    if path not in archive.namelist() or PurePosixPath(path).suffix.lower() not in ('.png', '.jpg', '.jpeg'):
        return None
    # Store unchanged source bytes for Blender's exporter, outside the project asset directory.
    base = ROOT / '.tools/lab_wardrobe_textures' / Path(archive.filename).stem
    base.mkdir(parents=True, exist_ok=True)
    target = base / PurePosixPath(path).name
    if not target.is_file():
        target.write_bytes(archive.read(path))
    return bpy.data.images.load(str(target), check_existing=True)


def material(name, color, archive=None, entry='', settings=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = False
    shader = mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value = (*color, 1.0)
    shader.inputs['Roughness'].default_value = .83
    if archive is not None and settings:
        image = local_image(archive, settings.get('customTexture_MainTex', ''), entry)
        if image is not None:
            pixels = mat.node_tree.nodes.new('ShaderNodeTexImage')
            pixels.image = image
            mat.node_tree.links.new(pixels.outputs['Color'], shader.inputs['Base Color'])
        image = local_image(archive, settings.get('customTexture_BumpMap', ''), entry)
        if image is not None:
            pixels = mat.node_tree.nodes.new('ShaderNodeTexImage')
            pixels.image = image
            pixels.image.colorspace_settings.name = 'Non-Color'
            normal = mat.node_tree.nodes.new('ShaderNodeNormalMap')
            normal.inputs['Strength'].default_value = .22
            mat.node_tree.links.new(pixels.outputs['Color'], normal.inputs['Color'])
            mat.node_tree.links.new(normal.outputs['Normal'], shader.inputs['Normal'])
    return mat


def smooth(low, high, x):
    t = max(0.0, min(1.0, (x - low) / (high - low)))
    return t*t*(3-2*t)


class Fit:
    def __init__(self, model_dir, obj_dir):
        self.profile = json.loads((model_dir / 'shape_profile.json').read_text())
        self.rig = bpy.data.objects['StudentRig']
        self.body = bpy.data.objects['RiggingBase_COMPLETE_NOT_EXPORTED']
        self.body.data.calc_loop_triangles()
        self.points = [v.co.copy() for v in self.body.data.vertices]
        self.triangles = [tuple(t.vertices) for t in self.body.data.loop_triangles]
        self.bvh = BVHTree.FromPolygons(self.points, self.triangles, all_triangles=True)
        bone_names = {g.index: g.name for g in self.body.vertex_groups}
        self.weights = [{bone_names[g.group]: g.weight for g in v.groups} for v in self.body.data.vertices]
        raw, normals = [], []
        for line in (obj_dir / 'source/femalecustom.obj').open():
            if line.startswith(('v ', 'vn ')):
                x, y, z = map(float, line.split()[1:4])
                (raw if line.startswith('v ') else normals).append(Vector((x, -z, y)))
        assert len(raw) == len(normals) == 24928
        self.feet = min(point.z for point in raw)
        self.raw = [point - Vector((0, 0, self.feet)) for point in raw]
        self.normals = normals

    def garment_fit(self, point):
        p = self.profile
        x, y, z = point
        influence = (1-smooth(p['full_region_half_width_m'], p['unchanged_arm_start_m'], abs(x)))
        influence *= smooth(*p['lower_fade_m'], z) * (1-smooth(*p['upper_fade_m'], z))
        width = 1+(p['width_scale']-1)*influence
        depth = 1+(p['depth_scale']-1)*influence
        depth *= 1+(p.get('chest_depth_scale', 1)-1)*smooth(1.16,1.28,z)*(1-smooth(1.45,1.54,z))*influence
        return Vector((x*width, p['depth_center_m']+(y-p['depth_center_m'])*depth, z))

    def wrap(self, data, margin):
        result = []
        for indices, projections in data['wrap'][:len(data['positions'])]:
            ids = indices[1:]
            a, b, c = [self.raw[i] for i in ids]
            normal = (b-a).cross(c-a).normalized()
            if normal.dot(sum((self.normals[i] for i in ids), Vector())) < 0:
                normal = -normal
            tangent = (a+b+c)*.33333-a
            n, u, v = projections[:3]
            result.append(self.garment_fit(a+tangent*u-tangent.cross(normal)*v+normal*(n+margin)))
        return result

    def skin(self, obj, kind):
        groups = {b.name: obj.vertex_groups.new(name=b.name) for b in self.rig.data.bones}
        for v in obj.data.vertices:
            at, _, triangle, _ = self.bvh.find_nearest(v.co)
            indices = self.triangles[triangle]
            bary = barycentric_transform(at, *(self.points[i] for i in indices),
                                         Vector((1,0,0)), Vector((0,1,0)), Vector((0,0,1)))
            blend = {}
            for index, strength in zip(indices, bary):
                for bone, weight in self.weights[index].items():
                    blend[bone] = blend.get(bone, 0) + max(0, strength)*weight
            if kind == 'skirt':
                thigh = max(0.0, min(1.0, (1.00-v.co.z)/.10))*.98
                left = max(0.0, min(1.0, .5+v.co.x/.12))
                blend = {'Student_hips': 1-thigh, 'Student_leftUpperLeg': thigh*left, 'Student_rightUpperLeg': thigh*(1-left)}
            weights = sorted(((b,w) for b,w in blend.items() if w > .0001), key=lambda item:-item[1])[:4]
            total = sum(w for _,w in weights)
            assert total > 0
            for bone, weight in weights:
                groups[bone].add([v.index], weight/total, 'REPLACE')
        obj.parent = self.rig
        obj.modifiers.new('WardrobeSkin', 'ARMATURE').object = self.rig


def mesh_object(name, points, faces):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(points, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    return obj


def write_gltf(path, objects, rig=None):
    bpy.ops.object.select_all(action='DESELECT')
    for obj in objects + ([rig] if rig is not None else []):
        obj.select_set(True)
    bpy.context.view_layer.objects.active = rig or objects[0]
    bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', use_selection=True,
                              export_animations=False, export_morph=False, export_yup=True)
    for obj in objects:
        bpy.data.objects.remove(obj, do_unlink=True)


def chosen_layers(archive, choice):
    if isinstance(choice, tuple):
        return [(named_member(archive, name + '.vab', 'Custom/Hair/Female/'), {}) for name in choice]
    preset = json.loads(archive.read(named_member(archive, choice)))
    table = {entry['id']: entry for entry in preset['storables']}
    return [(item['id'].split(':/', 1)[1][:-4]+'.vab', table.get(item['internalId']+'Sim', {}))
            for item in table['geometry']['hair'] if item.get('enabled') == 'true' and item.get('internalId') and '/Female/' in item['id']]


def hair_object(archive, choice, fit, lashes=False):
    points, faces, uv, fibers = [], [], [], []
    colors = None
    guide_count = 0
    center = Vector((0.0, 0.013, 1.683))
    # Use an actual fitted scalp from the source student, under the authored guides.
    for polygon in ([] if lashes else fit.body.data.polygons):
        if not fit.body.data.materials[polygon.material_index].name.startswith(('Head-', 'Face-')):
            continue
        seeds = [(fit.body.data.vertices[i].co.copy(), fit.body.data.vertices[i].normal.copy(), 0.18) for i in polygon.vertices]
        clipping = _clip_polygon(_clip_polygon(seeds, _hairline_distance), _ear_distance)
        if len(clipping) < 3:
            continue
        first = len(points)
        for p, n, height in clipping:
            points.append(p+n*.0016)
            uv.append((.5,height))
            fibers.append((.5,0.0))
        faces.append(tuple(range(first,len(points))))

    for path, overrides in chosen_layers(archive, choice):
        binary = archive.read(path)
        if b'DAZMesh' in binary[:40]:
            # Replace VaM's scalp texture layers with the fitted cap made above.
            continue
        source = read_hair(binary)
        settings = json.loads(archive.read(path[:-1]+'j'))['storables']
        style = {**next((x for x in settings if x['id'].endswith('Sim')), {}), **overrides}
        if colors is None or len(source['strands']) > 200:
            def tone(key):
                hsv = style.get(key, {})
                return colorsys.hsv_to_rgb(float(hsv.get('h',0)), float(hsv.get('s',.2)), max(.025,float(hsv.get('v',.14))))
            colors = [tone('rootColor'), tone('tipColor')]
        for strand in source['strands']:
            curve = [Vector((-x,-z,y-fit.feet)) for x,y,z in strand]
            if lashes:
                anchor = curve[0].copy()
                curve = [anchor + (point-anchor)*.55 for point in curve]
            if not (1.565 < curve[0].z < 1.91) or any(abs(p.x) > .62 or abs(p.y) > .62 or not .62 < p.z < 1.99 for p in curve):
                continue
            length = sum((b-a).length for a,b in zip(curve,curve[1:]))
            if length < (.003 if lashes else .018):
                continue
            guide_count += 1
            curve = _resample(curve, max(8,min(23,int(length/.016))))
            for strand_index in range(1 if lashes else 2):
                start = len(points)
                for step, p in enumerate(curve):
                    t = step/(len(curve)-1)
                    tangent = (curve[min(step+1,len(curve)-1)]-curve[max(0,step-1)]).normalized()
                    radial = (p-center).normalized()
                    right = tangent.cross(radial).normalized()
                    if right.length_squared < .1:
                        right = Vector((1,0,0))
                    normal = right.cross(tangent).normalized()
                    if normal.dot(radial) < 0:
                        normal = -normal
                    width = (.00032 if lashes else (.0024 if length < .14 else .0034))*(1-.91*t**2.2)
                    if not lashes:
                        p = p + right * ((strand_index-.5)*.0022) + radial*.0015
                    points.extend((p-right*width,p+normal*width*.16,p+right*width))
                    uv.extend(((0,1-t),(.5,1-t),(1,1-t)))
                    motion = 0.0 if lashes else min(1.0, max(0, length-.06)*4.0)*t*t
                    # Blender flips V when exporting glTF.
                    fibers.extend((((guide_count*.618+strand_index*.41)%1.0, 1-motion),)*3)
                    if step:
                        a = start+(step-1)*3
                        b = a+3
                        faces.extend(((a,b,b+1,a+1),(a+1,b+1,b+2,a+2)))
    assert guide_count >= (24 if lashes else 46), 'Too few usable guides'
    obj = mesh_object('LabLashes' if lashes else 'LabHair', points, faces)
    tex = obj.data.uv_layers.new(name='UVMap')
    motion = obj.data.uv_layers.new(name='StrandDetail')
    for loop in obj.data.loops:
        tex.data[loop.index].uv = uv[loop.vertex_index]
        motion.data[loop.index].uv = fibers[loop.vertex_index]
    obj.data.materials.append(material('LabHair', colors[0]))
    return obj, colors, guide_count


def clothed_mesh(archive, stem, kind, fit):
    entry = named_member(archive, stem+'.vab', 'Custom/Clothing/Female/')
    data = read_clothing(archive.read(entry))
    vertices = fit.wrap(data, .003 if kind != 'socks' else .004)
    if kind == 'blouse':
        waist = max(v.co.z for v in bpy.data.objects['OriginalSkirt'].data.vertices)
        hem = min(v.z for v in vertices)
        overlap = max(0.0, hem-waist+.04)
        for v in vertices:
            v.z -= overlap*(1-smooth(hem, hem+.15, v.z))
    obj = mesh_object('LabGarment', vertices, [vertices for _,vertices in data['faces']])
    settings = json.loads(archive.read(entry[:-1]+'j'))['storables']
    for label in data['materials']:
        override = next((s for s in settings if s['id'].endswith('Material'+label)), None)
        if override is None:
            override = next((s for s in settings if 'customTexture_MainTex' in s), {})
        obj.data.materials.append(material(label, (1,1,1), archive, entry, override))
    uv = obj.data.uv_layers.new(name='UVMap')
    for polygon, (slot, coordinates) in zip(obj.data.polygons,data['uv_faces']):
        polygon.material_index = slot
        for loop, index in zip(polygon.loop_indices, coordinates):
            uv.data[loop].uv = data['uvs'][index]
    fit.skin(obj, kind)
    return obj, entry


def restore_arm_skin(fit):
    original = bpy.data.objects['OriginalBlouse']
    cuff = min(.635, max(abs(v.co.x) for v in original.data.vertices)-.012)
    sleeves = fit.body.copy()
    sleeves.data = fit.body.data.copy()
    sleeves.name = 'LabArmSkin'
    sleeves.hide_render = sleeves.hide_viewport = False
    bpy.context.collection.objects.link(sleeves)
    bm = bmesh.new()
    bm.from_mesh(sleeves.data)
    discard = []
    for face in bm.faces:
        center = face.calc_center_median()
        name = sleeves.data.materials[face.material_index].name
        if not (1.32 < center.z and .19 < abs(center.x) <= cuff and name.startswith(('Shoulders-', 'Forearms-'))):
            discard.append(face)
    bmesh.ops.delete(bm, geom=discard, context='FACES')
    bm.to_mesh(sleeves.data)
    bm.free()
    # The Lab binds this geometry to the student's existing arm shader.
    sleeves.data.materials.clear()
    sleeves.data.materials.append(material('LabArmSkin', (1,1,1)))
    for polygon in sleeves.data.polygons:
        polygon.material_index = 0
    if not sleeves.data.polygons:
        bpy.data.objects.remove(sleeves, do_unlink=True)
        return []
    return [sleeves]


def build(actors, part=None):
    OUTPUT.mkdir(parents=True, exist_ok=True)
    (OUTPUT / '.gdignore').touch()
    payload = OUTPUT / 'wardrobe'
    payload.mkdir(exist_ok=True)
    catalog = {kind: [] for kind in ('hair','lashes','blouse','skirt','socks')}
    for id, (pack,label,_) in HAIR.items():
        catalog['hair'].append({'id':id, 'label':label, 'source':pack, 'models':{}})
    for kind, (pack,label,_) in CLOTHES.items():
        catalog[kind].append({'id':kind+'_source', 'label':label, 'source':pack, 'models':{}})
    for id, (label, _) in LASHES.items():
        catalog['lashes'].append({'id':id, 'label':label, 'source':'AT5.[Hair]AT5H06.5', 'models':{}})
    if (OUTPUT/'wardrobe.json').is_file():
        previous = json.loads((OUTPUT/'wardrobe.json').read_text(encoding='utf-8'))
        for kind, records in catalog.items():
            for record in records:
                old = next((entry for entry in previous.get(kind, []) if entry['id'] == record['id']), {})
                record['models'].update(old.get('models', {}))
    for identity in actors:
        name, raw = ACTORS[identity]
        directory = ROOT / 'assets/characters' / name
        bpy.ops.wm.open_mainfile(filepath=str(directory / 'dcc/heroine_editable.blend'))
        fit = Fit(directory, ROOT / 'assets/characters' / raw)
        for record in (catalog['hair'] if part in (None, 'hair') else []):
            pack, _, choice = HAIR[record['id']]
            with ZipFile(ARCHIVES/(pack+'.var')) as archive:
                obj, colors, count = hair_object(archive, choice, fit)
                name_in_catalog = f'wardrobe/{identity}_{record["id"]}.glb'
                write_gltf(OUTPUT/name_in_catalog, [obj])
                record['models'][identity] = {'file':name_in_catalog,'colors':colors,'guides':count}
                print('LAB_HAIR', identity, record['id'], count, flush=True)
        with ZipFile(ARCHIVES/'AT5.[Hair]AT5H06.5.var') as archive:
            for record in (catalog['lashes'] if part in (None, 'lashes') else []):
                obj, _colors, count = hair_object(archive, LASHES[record['id']][1], fit, lashes=True)
                relative = f'wardrobe/{identity}_{record["id"]}.glb'
                write_gltf(OUTPUT/relative, [obj])
                record['models'][identity] = {'file':relative, 'guides':count}
                print('LAB_LASHES', identity, record['id'], count, flush=True)
        for kind, (pack, _, stem) in CLOTHES.items():
            if part is not None and part != kind:
                continue
            with ZipFile(ARCHIVES/(pack+'.var')) as archive:
                obj, _entry = clothed_mesh(archive, stem, kind, fit)
                more = restore_arm_skin(fit) if kind == 'blouse' else []
                name_in_catalog = f'wardrobe/{identity}_{kind}.glb'
                write_gltf(OUTPUT/name_in_catalog, [obj] + more, fit.rig)
                catalog[kind][0]['models'][identity] = {'file':name_in_catalog}
                print('LAB_CLOTHING', identity, kind, flush=True)
    (OUTPUT/'wardrobe.json').write_text(json.dumps(catalog, ensure_ascii=False, indent=2)+'\n', encoding='utf-8')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--actor', choices=ACTORS, action='append')
    parser.add_argument('--part', choices=['hair', 'lashes', 'blouse', 'skirt', 'socks'])
    args = parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    build(args.actor or ACTORS.keys(), args.part)
