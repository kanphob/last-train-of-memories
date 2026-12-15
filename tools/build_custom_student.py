"""Build an independent character from the user's OBJ/VaM preset.
No mesh, rig, hair, scene or definition from an existing game character is used.
Blender --background --python-exit-code 1 --python tools/build_custom_student.py
"""
import bpy, bmesh, json, math, sys, colorsys, struct, numpy as np
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform
ROOT=Path(__file__).resolve().parent.parent
sys.path.insert(0,str(ROOT/'tools'))
from vam_heroine_assets import extract
from custom_student_rig import create_rig,body_weights,bind
from student_volume_hair import create_volume_hair
from student_wardrobe_fit import fit_blouse
from student_face_shapes import add_face_shapes
BASE=ROOT/'assets/characters/scene03_custom'
OUT=ROOT/'assets/characters/custom_student'
OUT.mkdir(parents=True,exist_ok=True)
(OUT/'dcc').mkdir(exist_ok=True)
(OUT/'dcc/.gdignore').write_text('')
bpy.ops.wm.read_factory_settings(use_empty=True)
source_config=json.loads((OUT/'source_preset.json').read_text(encoding='utf-8-sig'))
assets=extract(source_config['vam_root'],OUT,source_config['preset_path'])
original_clothes=assets['clothes']
profile=json.loads((OUT/'material_profile.json').read_text(encoding='utf-8'))
profile['appearance']=json.loads((OUT/'appearance_profile.json').read_text(encoding='utf-8'))
iris_srgb=tuple(int(profile['appearance']['iris_color'][i:i+2],16)/255 for i in (0,2,4))
iris_linear=tuple(c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4 for c in iris_srgb)
shape=json.loads((OUT/'shape_profile.json').read_text(encoding='utf-8'))
assert .9<=shape['width_scale']<=1.05 and .9<=shape['depth_scale']<=1.05

def smoothstep(a,b,value):
    t=max(0.0,min(1.0,(value-a)/(b-a)))
    return t*t*(3.0-2.0*t)

def fit_student(point):
    # One continuous rest-space field fits body and clothes together. Preserve
    # head, hands, feet, height and joint locations so existing clips still bind.
    x,y,z=point
    influence=(1.0-smoothstep(shape['full_region_half_width_m'],shape['unchanged_arm_start_m'],abs(x)))
    influence*=smoothstep(*shape['lower_fade_m'],z)*(1.0-smoothstep(*shape['upper_fade_m'],z))
    width=1.0+(shape['width_scale']-1.0)*influence
    depth=1.0+(shape['depth_scale']-1.0)*influence
    return Vector((x*width,shape['depth_center_m']+(y-shape['depth_center_m'])*depth,z))

def image_node(material,path,linear=False):
    node=material.node_tree.nodes.new('ShaderNodeTexImage')
    node.image=bpy.data.images.load(str(path),check_existing=True)
    if linear: node.image.colorspace_settings.name='Non-Color'
    return node

def attach_normal(material,path,strength):
    texture=image_node(material,path,True)
    normal=material.node_tree.nodes.new('ShaderNodeNormalMap')
    normal.inputs['Strength'].default_value=strength
    material.node_tree.links.new(texture.outputs['Color'],normal.inputs['Color'])
    material.node_tree.links.new(normal.outputs['Normal'],material.node_tree.nodes.get('Principled BSDF').inputs['Normal'])
rig,mapping=create_rig()
before=set(bpy.data.objects)
bpy.ops.wm.obj_import(filepath=str(BASE/'prepared/female_rest.obj'),forward_axis='NEGATIVE_Z',up_axis='Y')
custom=next(o for o in set(bpy.data.objects)-before if o.type=='MESH')
custom.name='StudentBody'
bpy.ops.object.select_all(action='DESELECT'); custom.select_set(True)
bpy.context.view_layer.objects.active=custom
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
feet=min(v.co.z for v in custom.data.vertices)
for v in custom.data.vertices: v.co.z-=feet
original_body_points=[v.co.copy() for v in custom.data.vertices]
for vertex in custom.data.vertices: vertex.co=fit_student(vertex.co)
max_fit_displacement=max((v.co-old).length for v,old in zip(custom.data.vertices,original_body_points))
assert max_fit_displacement<.025, 'Keep student fit small and natural'
custom.data.update()
bind(custom,rig,mapping,body_weights)

# Recover the original VaM clothing, including its own body-surface wrap anchors.
# The OBJ retains the same base vertex indices. UV polygons are separate in VAB.
raw_positions=[]; raw_normals=[]
for line in (BASE/'source/femalecustom.obj').open():
    if line.startswith('v '):
        x,y,z=map(float,line.split()[1:4]); raw_positions.append(Vector((x,-z,y-feet)))
    elif line.startswith('vn '):
        x,y,z=map(float,line.split()[1:4]); raw_normals.append(Vector((x,-z,y)))
assert len(raw_positions)==len(raw_normals)==24928
custom.data.calc_loop_triangles()
body_points=[v.co.copy() for v in custom.data.vertices]
body_triangles=[tuple(t.vertices) for t in custom.data.loop_triangles]
body_bvh=BVHTree.FromPolygons(body_points,body_triangles,all_triangles=True)
body_group_names={g.index:g.name for g in custom.vertex_groups}
source_weights=[{body_group_names[g.group]:g.weight for g in v.groups} for v in custom.data.vertices]
wardrobe=[]
wardrobe_fit={}
for item in original_clothes:
    data=item['mesh']; points=[]
    for indices,projections in data['wrap'][:len(data['positions'])]:
        ids=indices[1:]
        assert all(0<=i<len(raw_positions) for i in ids)
        a,b,c=[raw_positions[i] for i in ids]
        smooth_normal=sum((raw_normals[i] for i in ids),Vector()).normalized()
        normal=(b-a).cross(c-a).normalized()
        if normal.dot(smooth_normal)<0: normal=-normal
        tangent=(a+b+c)*.33333-a
        # VaM exports OBJ with a handedness reflection; reverse this basis axis.
        bitangent=-tangent.cross(normal)
        n,u,v=projections[:3]
        margin=.00015 if item['label'].startswith('OriginalEye') else (.001 if item['label']=='OriginalStockings' else .002)
        point=a+tangent*u+bitangent*v+normal*(n+margin)
        assert all(math.isfinite(x) for x in point) and point.length<3
        points.append(fit_student(point))
    mesh=bpy.data.meshes.new(item['label'])
    mesh.from_pydata(points,[],[face for mat,face in data['faces']]); mesh.update()
    obj=bpy.data.objects.new(item['label'],mesh); bpy.context.collection.objects.link(obj)
    uv=mesh.uv_layers.new(name='UVMap')
    hidden=set()
    for i,(name,settings) in enumerate(zip(data['materials'],item['materials'])):
        material=bpy.data.materials.new(item['label']+'_'+name); material.use_nodes=True
        material.use_backface_culling=False
        bsdf=material.node_tree.nodes.get('Principled BSDF')
        hsv=settings.get('Diffuse Color',{'h':'0','s':'0','v':'1'})
        color=colorsys.hsv_to_rgb(*[float(hsv[k]) for k in 'hsv'])
        bsdf.inputs['Base Color'].default_value=(*color,1)
        bsdf.inputs['Roughness'].default_value=.85
        if settings.get('local_diffuse'):
            tex=material.node_tree.nodes.new('ShaderNodeTexImage')
            tex.image=bpy.data.images.load(settings['local_diffuse'],check_existing=True)
            material.node_tree.links.new(tex.outputs['Color'],bsdf.inputs['Base Color'])
        if settings.get('local_normal'):
            attach_normal(material,settings['local_normal'],.3)
        if item['label']=='OriginalStockings' or item['label'].startswith('OriginalEye'):
            if hasattr(material,'surface_render_method'): material.surface_render_method='DITHERED'
            bsdf.inputs['Alpha'].default_value=max(0,min(1,1+float(settings.get('Alpha Adjust','0'))))
            if settings.get('local_alpha'):
                texture=image_node(material,settings['local_alpha'],True)
                pixels=np.empty(len(texture.image.pixels),dtype=np.float32)
                texture.image.pixels.foreach_get(pixels)
                alpha_var=np.ptp(pixels.reshape((-1,4))[::128,3])
                channel='a' if alpha_var>.001 else 'r'
                profile['materials'][material.name]['alpha_channel']=channel
                material.node_tree.links.new(texture.outputs['Alpha' if channel=='a' else 'Color'],bsdf.inputs['Alpha'])
        if float(settings.get('Alpha Adjust','0'))<=-.99 or settings.get('hideMaterial')=='true': hidden.add(i)
        mesh.materials.append(material)
    for polygon,(_,face_uv),(mat,face) in zip(mesh.polygons,data['uv_faces'],data['faces']):
        polygon.material_index=mat; polygon.use_smooth=True
        for loop,index in zip(polygon.loop_indices,face_uv): uv.data[loop].uv=data['uvs'][index]
    if item['label']=='OriginalBlouse': wardrobe_fit=fit_blouse(mesh)
    vertex_groups={b.name:obj.vertex_groups.new(name=b.name) for b in rig.data.bones}
    for vertex in mesh.vertices:
        point,_,index,_=body_bvh.find_nearest(vertex.co)
        indices=body_triangles[index]; a,b,c=[body_points[i] for i in indices]
        bary=barycentric_transform(point,a,b,c,Vector((1,0,0)),Vector((0,1,0)),Vector((0,0,1)))
        blend={}
        for i,t in zip(indices,bary):
            for name,w in source_weights[i].items(): blend[name]=blend.get(name,0)+max(0,t)*w
        if item['label']=='OriginalRibbon': blend={mapping['upperChest']:1.0}
        if item['label'].startswith('OriginalEye'): blend={mapping['head']:1.0}
        if item['label']=='OriginalSkirt':
            # Below the waistband follow the corresponding thigh closely;
            # a large hip share lets the running knee pass through the front.
            t=max(0.0,min(1.0,(1.00-vertex.co.z)/.10))*.98
            left=max(0.0,min(1.0,.5+vertex.co.x/.12))
            blend={mapping['hips']:1.0-t,mapping['leftUpperLeg']:t*left,mapping['rightUpperLeg']:t*(1-left)}
        top=sorted(((n,w) for n,w in blend.items() if w>.0001),key=lambda p:-p[1])[:4]
        total=sum(w for n,w in top)
        assert total>0
        for name,w in top: vertex_groups[name].add([vertex.index],w/total,'REPLACE')
    if hidden or item['label']=='OriginalStockings':
        bm=bmesh.new(); bm.from_mesh(mesh)
        bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.material_index in hidden or (item['label']=='OriginalStockings' and (f.calc_center_median().z>.91 or f.calc_center_median().z<.06))],context='FACES')
        bm.to_mesh(mesh); bm.free()
    obj.parent=rig; modifier=obj.modifiers.new('HumanoidSkin','ARMATURE'); modifier.object=rig
    wardrobe.append(obj)


hair,loose_hair,hair_physics=create_volume_hair(custom,rig,mapping,bind)
guide_count=0

# Keep the complete weighted base in the editable .blend, but exclude its covered
# skin at runtime. This prevents body/uniform penetration without double surfaces.
full_body = custom.copy(); full_body.data = custom.data.copy()
full_body.name = 'RiggingBase_COMPLETE_NOT_EXPORTED'
bpy.context.collection.objects.link(full_body)
full_body.hide_render = True; full_body.hide_viewport = True
bm = bmesh.new(); bm.from_mesh(custom.data)
remove = []
for f in bm.faces:
    center = f.calc_center_median()
    name = custom.data.materials[f.material_index].name
    head_neck = center.z > 1.515 or (center.z > 1.40 and abs(center.x)<.065)
    hands = abs(center.x) > .635 and center.z > 1.32
    legs = .060 < center.z < .900
    covered = not (head_neck or hands or legs)
    # Never export body parts beneath opaque clothes or unresolved alpha cards.
    if covered or any(token in name for token in ['defaultMat','Eyelashes','Cornea','EyeReflection','Tear']):
        remove.append(f)
bmesh.ops.delete(bm, geom=remove, context='FACES')
bm.to_mesh(custom.data); bm.free()


# Native skin handoff; game's wrapper installs the soft-toon surface presets.
for material in custom.data.materials:
    if not material: continue
    material.use_nodes=True
    bsdf=next(n for n in material.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    role=None
    if any(material.name.startswith(n) for n in ['Face-','Lips-','Nostrils-']): role='face_base.png'
    elif any(material.name.startswith(n) for n in ['Head-','Neck-','Ears-','Torso-','Hips-']): role='torso_base.png'
    elif any(material.name.startswith(n) for n in ['Legs-','Hands-','Shoulders-','Forearms-','Feet-','Fingernails-','Toenails-']): role='limbs_base.png'
    if role:
        for link in list(bsdf.inputs['Base Color'].links): material.node_tree.links.remove(link)
        tex=material.node_tree.nodes.new('ShaderNodeTexImage')
        tex.image=bpy.data.images.load(str(OUT/'textures'/role),check_existing=True)
        material.node_tree.links.new(tex.outputs['Color'],bsdf.inputs['Base Color'])
        prefix='face' if role=='face_base.png' else ('limbs' if role=='limbs_base.png' else 'torso')
        normal_path=profile['body_maps'].get(prefix+'NormalUrl')
        if normal_path: attach_normal(material,OUT/normal_path,.22)
    bsdf.inputs['Roughness'].default_value=.78
    if 'Specular IOR Level' in bsdf.inputs: bsdf.inputs['Specular IOR Level'].default_value=.2
    if material.name.startswith('Irises'): bsdf.inputs['Base Color'].default_value=(*iris_linear,1)
    if material.name.startswith('Pupils'): bsdf.inputs['Base Color'].default_value=(.005,.003,.002,1)
    if material.name.startswith('Sclera'): bsdf.inputs['Base Color'].default_value=(.85,.85,.8,1)
    if any(material.name.startswith(s) for s in ['Gums','Tongue','InnerMouth']): bsdf.inputs['Base Color'].default_value=(.22,.055,.06,1)


runtime_meshes=[custom,hair,loose_hair]+wardrobe
for obj in list(bpy.context.scene.objects):
    if obj not in [rig,full_body]+runtime_meshes: bpy.data.objects.remove(obj,do_unlink=True)
for obj in (custom,next(o for o in wardrobe if o.name=='OriginalBlouse'),next(o for o in wardrobe if o.name=='OriginalStockings')):
    decimate=obj.modifiers.new('GameplayReduction','DECIMATE')
    decimate.ratio=.85 if obj==custom else .55
    decimate.use_collapse_triangulate=True
# Apply reduction before adding morph targets; exported morphs and skin must
# have identical topology. Never apply the armature modifier or change rests.
for obj in runtime_meshes:
    bpy.context.view_layer.objects.active=obj
    for modifier in list(obj.modifiers):
        if modifier.type=='DECIMATE': bpy.ops.object.modifier_apply(modifier=modifier.name)
face_shapes=add_face_shapes(custom)
rig['identity_id']='custom_student_01'
rig['source_body']='femalecustom.obj'
rig['independent_rig']=True
bpy.ops.object.select_all(action='DESELECT')
for obj in [rig]+runtime_meshes: obj.select_set(True)
bpy.context.view_layer.objects.active=rig
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'dcc/heroine_editable.blend'))
bpy.ops.export_scene.gltf(filepath=str(OUT/'heroine_skinned.glb'),export_format='GLB',use_selection=True,export_animations=False,export_skins=True,export_all_influences=False,export_morph=True,export_yup=True,export_apply=False)
# Keep source tint factors in the portable GLB as well as the Godot material.
# Blender's direct image link otherwise exports a white factor for tinted cloth.
glb_path=OUT/'heroine_skinned.glb'
glb_bytes=glb_path.read_bytes(); json_size=struct.unpack_from('<I',glb_bytes,12)[0]
gltf=json.loads(glb_bytes[20:20+json_size])
for material in gltf.get('materials',[]):
    settings=profile['materials'].get(material.get('name',''),{}).get('settings',{})
    if settings.get('Diffuse Color'):
        hsv=settings['Diffuse Color']; tint=colorsys.hsv_to_rgb(*[float(hsv[k]) for k in 'hsv'])
        factor=material.setdefault('pbrMetallicRoughness',{}).setdefault('baseColorFactor',[1,1,1,1])
        factor[:3]=tint
    if material.get('name','').startswith(('OriginalStockings','OriginalEye')):
        material['alphaMode']='BLEND'
    if material.get('name','').startswith('Irises'):
        material.setdefault('pbrMetallicRoughness',{})['baseColorFactor']=[*iris_linear,1]
json_bytes=json.dumps(gltf,separators=(',',':')).encode('utf-8')
json_bytes+=b' '*((-len(json_bytes))%4)
tail=glb_bytes[20+json_size:]
glb_path.write_bytes(struct.pack('<III',0x46546C67,2,20+len(json_bytes)+len(tail))+struct.pack('<II',len(json_bytes),0x4E4F534A)+json_bytes+tail)
report={'identity_id':'custom_student_01','independent_rig':True,'existing_character_dependencies':[],
'body_source':'femalecustom.obj','rigging':'54 mapped humanoid bones plus spring hair chains; normalized anatomical weights and barycentric garment transfer',
'humanoid_bones':mapping,'bones':len(rig.data.bones),'hair_guides_rebuilt':guide_count,
'runtime_meshes':{o.name:{'source_vertices':len(o.data.vertices),'source_triangles':sum(len(p.vertices)-2 for p in o.data.polygons)} for o in runtime_meshes},
'max_influences':4,'clothing':'original preset blouse, ribbon, skirt and loafers from VAB geometry/UV/wrap data',
'hair':'fresh volumetric shell, layered fringe, side lobes and four-lobe ponytail; no old groom geometry or VRM parts',
'makeup':'original face diffuse plus independent alpha makeup texture in Godot',
'source_preset':profile['preset'],'var_materials':True,'stockings':True,'eye_overlays':4,
'head_fit_revision':6,'cap_ear_polygons':0,'side_hair_coverage':'new volume design with ear openings and layered side locks',
'loose_hair':{'nape':8,'rear_sweep':hair_physics['static_lobes'],'crown':0,'tail':4},'hair_physics':hair_physics,
'shape_profile':shape,'max_fit_displacement_m':max_fit_displacement,
'wardrobe_fit':wardrobe_fit,'appearance':profile['appearance'],
'face_shapes':face_shapes,
'limits':['automatic weighting requires manual deformation polish','hands rigid to wrist; facial shapes are an initial pass without voice-based lipsync','spring hair uses approximate head/ear/neck/chest colliders, without strand self-collision or cloth simulation','runtime covered skin removed; complete weighted base retained in blend','source Nanako package metadata CC BY-NC-SA; clothing CC BY; see provenance']}
(OUT/'build_report.json').write_text(json.dumps(report,indent=2))
(OUT/'material_profile.json').write_text(json.dumps(profile,indent=2,ensure_ascii=False),encoding='utf-8')
print('CUSTOM_STUDENT_BUILT',json.dumps(report))
