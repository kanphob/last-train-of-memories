"""Read-only Blender inspection of cap provenance and guide placement."""
import bpy, json, sys
from pathlib import Path
from collections import Counter
from mathutils import Vector
ROOT=Path(__file__).resolve().parent.parent
sys.path.insert(0,str(ROOT/'tools'))
from vam_heroine_assets import read_hair
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'assets/characters/custom_student/dcc/heroine_editable.blend'))
body=bpy.data.objects['RiggingBase_COMPLETE_NOT_EXPORTED']
parts={}
cap_counts=Counter()
for polygon in body.data.polygons:
    name=body.data.materials[polygon.material_index].name
    c=polygon.center
    if c.z>1.55:
        points=[body.data.vertices[i].co for i in polygon.vertices]
        part=parts.setdefault(name,{'vertices':[],'polygons':0})
        part['vertices']+=points
        part['polygons']+=1
    if c.z>1.730 or (c.z>1.60 and c.y>.025) or (c.z>1.64 and abs(c.x)>.069): cap_counts[name]+=1
for part in parts.values():
    points=part.pop('vertices')
    part['min']=[min(v[i] for v in points) for i in range(3)]
    part['max']=[max(v[i] for v in points) for i in range(3)]
hair=[]
for path in sorted((ROOT/'assets/characters/custom_student/vam_source').glob('HairGuide_*.vab')):
    strands=read_hair(path.read_bytes())['strands']
    if not strands:
        hair.append({'label':path.stem,'strands':0})
        continue
    points=[Vector((-x,-z,y)) for strand in strands for x,y,z in strand]
    roots=[Vector((-s[0][0],-s[0][2],s[0][1])) for s in strands]
    hair.append({'label':path.stem,'strands':len(strands),'root_min':[min(v[i] for v in roots) for i in range(3)],'root_max':[max(v[i] for v in roots) for i in range(3)],'min':[min(v[i] for v in points) for i in range(3)],'max':[max(v[i] for v in points) for i in range(3)]})
report={'body_head_material_bounds':parts,'old_cap_polygons_by_material':dict(cap_counts),'guides':hair}
(ROOT/'test-results/student-head-inspection.json').write_text(json.dumps(report,indent=2))
print('HEAD_INSPECTION',json.dumps(report))
