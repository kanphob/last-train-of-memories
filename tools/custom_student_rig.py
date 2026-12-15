"""Original landmark rig and guide-mesh hair for the user's OBJ. No donor avatar."""
import bpy, math
from mathutils import Vector
from mathutils.bvhtree import BVHTree

def create_rig():
    data=bpy.data.armatures.new('CustomStudentHumanoid')
    rig=bpy.data.objects.new('StudentRig',data); bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active=rig; rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    mapping={}
    def add(key,head,tail,parent=None):
        bone=data.edit_bones.new('Student_'+key)
        bone.head=head; bone.tail=tail
        if parent: bone.parent=data.edit_bones[mapping[parent]]
        mapping[key]=bone.name
    add('hips',(0,0,.98),(0,0,1.10))
    add('spine',(0,0,1.10),(0,-.01,1.26),'hips')
    add('chest',(0,-.01,1.26),(0,.01,1.40),'spine')
    add('upperChest',(0,.01,1.40),(0,.01,1.51),'chest')
    add('neck',(0,.01,1.51),(0,.01,1.59),'upperChest')
    add('head',(0,.01,1.59),(0,.01,1.77),'neck')
    add('leftEye',(.033,-.066,1.68),(.033,-.09,1.68),'head')
    add('rightEye',(-.033,-.066,1.68),(-.033,-.09,1.68),'head')
    for side,sign in [('left',1),('right',-1)]:
        def p(x,y,z): return (sign*x,y,z)
        add(side+'Shoulder',p(.035,.025,1.435),p(.180,.025,1.445),'upperChest')
        add(side+'UpperArm',p(.180,.025,1.445),p(.435,-.01,1.470),side+'Shoulder')
        add(side+'LowerArm',p(.435,-.01,1.470),p(.650,-.09,1.455),side+'UpperArm')
        add(side+'Hand',p(.650,-.09,1.455),p(.710,-.13,1.455),side+'LowerArm')
        add(side+'UpperLeg',p(.100,.005,.955),p(.105,.015,.535),'hips')
        add(side+'LowerLeg',p(.105,.015,.535),p(.105,.030,.095),side+'UpperLeg')
        add(side+'Foot',p(.105,.030,.095),p(.105,-.12,.045),side+'LowerLeg')
        add(side+'Toes',p(.105,-.12,.045),p(.105,-.17,.045),side+'Foot')
        for finger,y,length in [('Thumb',-.11,.06),('Index',-.105,.075),('Middle',-.13,.085),('Ring',-.155,.075),('Little',-.175,.055)]:
            segments=['Metacarpal','Proximal','Distal'] if finger=='Thumb' else ['Proximal','Intermediate','Distal']
            x=.670 if finger=='Thumb' else .700
            parent=side+'Hand'
            for i,segment in enumerate(segments):
                key=side+finger+segment
                add(key,p(x+i*length/3,y,1.445),p(x+(i+1)*length/3,y,1.445),parent)
                parent=key
    bpy.ops.object.mode_set(mode='OBJECT')
    rig.select_set(False)
    return rig,mapping

def blend_pair(a,b,t):
    t=max(0.0,min(1.0,t)); return {a:1.0-t,b:t}

def body_weights(point):
    x,y,z=point; side='left' if x>0 else 'right'; x=abs(x)
    if z>1.55: return {'head':1.0}
    if x>.17 and z>1.32:
        if x>.635: return blend_pair(side+'LowerArm',side+'Hand',(x-.635)/.035)
        if x>.38: return blend_pair(side+'UpperArm',side+'LowerArm',(x-.38)/.10)
        return blend_pair('upperChest',side+'UpperArm',(x-.15)/.09)
    if z<.98:
        if z>.89: return blend_pair(side+'UpperLeg','hips',(z-.89)/.09)
        if z>.46: return blend_pair(side+'LowerLeg',side+'UpperLeg',(z-.46)/.15)
        if z>.07: return blend_pair(side+'Foot',side+'LowerLeg',(z-.07)/.12)
        return {side+'Foot':1.0}
    chain=[('hips',.98),('spine',1.10),('chest',1.26),('upperChest',1.40),('neck',1.51),('head',1.59)]
    for (a,za),(b,zb) in zip(chain,chain[1:]):
        if z<=zb: return blend_pair(a,b,(z-za)/(zb-za))
    return {'head':1.0}

def bind(obj,rig,mapping,weights):
    groups={key:obj.vertex_groups.new(name=name) for key,name in mapping.items()}
    for vertex in obj.data.vertices:
        blend=weights(vertex.co)
        top=sorted(((k,w) for k,w in blend.items() if w>.00001),key=lambda v:-v[1])[:4]
        total=sum(w for key,w in top)
        assert total>0
        for key,w in top: groups[key].add([vertex.index],w/total,'REPLACE')
    obj.parent=rig; mod=obj.modifiers.new('HumanoidSkin','ARMATURE'); mod.object=rig

def create_hair(body,guides,feet,rig,mapping):
    points=[]; faces=[]; texcoords=[]
    # Only scalp skin can become hair. The previous position-only mask copied
    # 748 ear polygons into the cap, coating the ear with black geometry.
    def hairline_distance(point):
        # Continuous piecewise-linear hairline; clip faces at the line rather
        # than selecting whole triangles, which made a sawtooth side silhouette.
        y=point.y
        if y<-.055: floor=1.721
        elif y<-.012: floor=1.721-.027*(y+.055)/.043
        elif y<.043: floor=1.694
        else: floor=1.694-.083*min(1.0,(y-.043)/.042)
        # Keep the temple and rear-side hair mass. Ear exclusion is by source
        # material, not a wide shaved band above and around the whole ear.
        side=min(1.0,max(0.0,(abs(point.x)-.050)/.012))
        if y<-.060: side_floor=1.721
        elif y<-.025: side_floor=1.721-.086*(y+.060)/.035
        elif y<.002: side_floor=1.635+.051*(y+.025)/.027
        elif y<.030: side_floor=1.686
        elif y<.065: side_floor=1.686-.080*(y-.030)/.035
        else: side_floor=1.606
        floor=floor*(1.0-side)+side_floor*side
        return point.z-floor
    used={}
    for polygon in body.data.polygons:
        name=body.data.materials[polygon.material_index].name
        if not name.startswith(('Head-','Face-')): continue
        samples=[(body.data.vertices[i].co.copy(),body.data.vertices[i].normal.copy()) for i in polygon.vertices]
        clipped=[]
        for previous,current in zip(samples[-1:]+samples[:-1],samples):
            dp=hairline_distance(previous[0]); dc=hairline_distance(current[0])
            if (dp>=0)!=(dc>=0):
                t=dp/(dp-dc)
                clipped.append((previous[0].lerp(current[0],t),previous[1].lerp(current[1],t).normalized()))
            if dc>=0: clipped.append(current)
        if len(clipped)<3: continue
        face=[]
        for position,normal in clipped:
            point=position+normal*.003
            key=tuple(round(value,7) for value in point)
            if key not in used:
                used[key]=len(points); points.append(point); texcoords.append((0,0))
            face.append(used[key])
        faces.append(face)
    bvh=BVHTree.FromPolygons(points,faces)
    count=0
    # Use the source scalp flow and one fringe, rather than layering duplicate
    # ponytail, temple curl, nape and wind-helper grooms over one another.
    guide_groups=[g for g in guides if g['label'] in ['HairGuide_1','HairGuide_7']]
    for group in guide_groups:
        surface_flow=group['label']=='HairGuide_1'
        strands=group['strands']; stride=max(1,math.ceil(len(strands)/(72 if surface_flow else 190)))
        for strand in strands[::stride]:
            if strand[0][1]<1.40: continue # exclude non-scalp groom data
            coords=[Vector((-x,-z,y-feet)) for x,y,z in strand]
            if surface_flow:
                # Project the short gathered-hair detail onto actual scalp.
                # Keep shallow, narrow ribbons instead of raised cornrow ribs.
                projected=[]
                for point in coords:
                    nearest,normal,_,distance=bvh.find_nearest(point)
                    if distance>.027 or hairline_distance(nearest)<.010: break
                    projected.append(nearest+normal*.0007)
                if len(projected)!=len(coords): continue
                coords=projected
            nearest,normal,_,distance=bvh.find_nearest(coords[0])
            shift=nearest+normal*.001-coords[0] if distance<.04 and not surface_flow else Vector()
            coords=[v+shift for v in coords]
            if (coords[-1]-coords[0]).length<.006: continue
            steps=min(len(coords),15)
            sample=[coords[round(i*(len(coords)-1)/(steps-1))] for i in range(steps)]
            start=len(points)
            for i,point in enumerate(sample):
                tangent=(sample[min(i+1,steps-1)]-sample[max(0,i-1)]).normalized()
                normal=(point-Vector((0,.01,1.68))).normalized()
                sideways=tangent.cross(normal).normalized()
                if sideways.length<.1: sideways=Vector((1,0,0))
                width=(.0016 if surface_flow else .0030)*(1.0-.96*(i/(steps-1))**2)
                points.extend([point-sideways*width,point+normal*(.00015 if surface_flow else .0005),point+sideways*width])
                texcoords.extend([(0.0,i/(steps-1)),(.5,i/(steps-1)),(1.0,i/(steps-1))])
                if i:
                    a=start+(i-1)*3; b=start+i*3
                    faces.extend([(a,b,b+1,a+1),(a+1,b+1,b+2,a+2)])
            count+=1
    # Fuller face-framing locks connect to the temple mass ahead of each ear.
    for sign in [-1,1]:
        for lock in range(6):
            start=len(points); steps=14
            for i in range(steps):
                t=i/(steps-1)
                center=Vector((sign*(.064+.008*math.sin(t*math.pi*.75)+lock*.0018),-.046-.009*math.sin(t*math.pi*.8),1.729-.125*t))
                width=.0020*(1.0-.97*t*t)
                side=Vector((sign*.7,.7,0)).normalized()*width
                points.extend([center-side,center+Vector((0,-.0004,0)),center+side])
                texcoords.extend([(0,t),(.5,t),(1,t)])
                if i:
                    a=start+(i-1)*3; b=start+i*3
                    faces.extend([(a,b,b+1,a+1),(a+1,b+1,b+2,a+2)])
            count+=1
        # Separate narrow locks behind the ear restore the side silhouette
        # without copying or painting any ear surface black.
        for lock in range(3):
            start=len(points); steps=13
            root,normal,_,_=bvh.find_nearest(Vector((sign*(.066+lock*.002),.053,1.703)))
            root+=normal*.001
            for i in range(steps):
                t=i/(steps-1)
                center=root+Vector((sign*.005*math.sin(t*math.pi),.010*math.sin(t*math.pi*.65),-.096*t))
                width=.0022*(1.0-.96*t*t)
                side=Vector((sign*.45,.9,0)).normalized()*width
                points.extend([center-side,center+Vector((sign*.0004,0,0)),center+side])
                texcoords.extend([(0,t),(.5,t),(1,t)])
                if i:
                    a=start+(i-1)*3; b=start+i*3
                    faces.extend([(a,b,b+1,a+1),(a+1,b+1,b+2,a+2)])
            count+=1
    # A closed, tapered sweep gives the tail volume without stacked sheets.
    anchor,anchor_normal,_,_=bvh.find_nearest(Vector((.060,.082,1.734)))
    anchor+=anchor_normal*.003
    centers=[]; rings=23; sides=16
    for i in range(rings):
        t=i/(rings-1)
        centers.append(anchor+Vector((.068*math.sin(t*math.pi*.53),.035*math.sin(t*math.pi*.75),-.323*t)))
    start=len(points)
    for i,center in enumerate(centers):
        t=i/(rings-1)
        tangent=(centers[min(i+1,rings-1)]-centers[max(0,i-1)]).normalized()
        axis=tangent.cross(Vector((0,1,0))).normalized()
        depth=tangent.cross(axis).normalized()
        radius=(.010+.020*math.sin(min(1.0,t/.38)*math.pi*.5))*(1.0-.94*t**1.4)
        for j in range(sides):
            angle=j*math.tau/sides
            clump=1.0+.035*math.cos(angle*5.0+.3*t)
            points.append(center+radius*clump*(axis*math.cos(angle)+depth*math.sin(angle)*.78))
            texcoords.append((j/sides,t))
            if i:
                a=start+(i-1)*sides+j; b=start+i*sides+j
                faces.append((a,start+(i-1)*sides+(j+1)%sides,start+i*sides+(j+1)%sides,b))
    faces.append(tuple(start+j for j in reversed(range(sides))))
    faces.append(tuple(start+(rings-1)*sides+j for j in range(sides)))
    mesh=bpy.data.meshes.new('NewGuideHair'); mesh.from_pydata(points,[],faces); mesh.update()
    uv=mesh.uv_layers.new(name='UVMap')
    for loop in mesh.loops: uv.data[loop.index].uv=texcoords[loop.vertex_index]
    obj=bpy.data.objects.new('NewGuideHair',mesh); bpy.context.collection.objects.link(obj)
    material=bpy.data.materials.new('StudentHair_Black'); material.use_nodes=True
    material.diffuse_color=(.012,.009,.016,1); material.use_backface_culling=False
    bsdf=material.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value=material.diffuse_color
    bsdf.inputs['Roughness'].default_value=.55
    mesh.materials.append(material)
    for polygon in mesh.polygons: polygon.use_smooth=True
    bind(obj,rig,mapping,lambda _: {'head':1.0})
    obj['scalp_materials']='Face, Head only; ears excluded'
    obj['head_fit_revision']=4
    from student_loose_hair import create_loose_hair
    loose,groups=create_loose_hair(bvh,centers,rig,mapping,bind)
    for label,total in groups.items(): loose[label+'_clumps']=total
    return obj,count,loose
