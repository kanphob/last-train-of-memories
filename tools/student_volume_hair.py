"""Fresh volumetric fringe/side-ponytail hairstyle with dedicated spring joints."""
import bpy, math
from mathutils import Vector

def create_volume_hair(body,rig,mapping,bind):
    static=([],[],[],[]); moving=([],[],[],[]); chains=[]
    center=Vector((0,.014,1.689)); radii=Vector((.091,.116,.119))
    fitted_samples=[]

    def fit_forehead(point):
        # Smooth field fitted to measured forehead cross-sections. Direct ray
        # hits at the temple boundary introduce kinks when a ray misses skin.
        # Preserve root volume and gradually draw the side fringe farther in.
        result=point.copy()
        if not 1.680 <= point.z < 1.780: return result
        t=max(0,min(1,(1.780-point.z)/.040)); t=t*t*(3-2*t)
        inset=(.008+.045*min(1,(abs(point.x)/.073)**2))*t
        result.y+=inset
        fitted_samples.append(inset)
        return result

    def shell(a,t):
        c=math.cos(a)
        floor=1.690+.036*c*c if c>=0 else 1.690-.080*(-c)**.40
        if c>=0: floor-=.052*math.exp(-((c-.40)/.18)**2)*abs(math.sin(a))**3
        end=math.acos(max(-1,min(1,(floor-center.z)/radii.z)))
        p=end*t
        point=center+Vector((radii.x*math.sin(p)*math.sin(a),-radii.y*math.sin(p)*c,radii.z*math.cos(p)))
        # Move the cap behind the closer fringe too, retaining side/rear volume.
        if c>.4:
            fitted=fit_forehead(point)
            t=max(0,min(1,(c-.4)/.4)); t=t*t*(3-2*t)
            point=point.lerp(fitted,t)
        return point

    vertices,faces,uvs,weights=static
    columns=64; rows=22
    for i in range(rows+1):
        for j in range(columns):
            vertices.append(shell(j*math.tau/columns,max(.0005,i/rows)))
            uvs.append((j/columns,i/rows)); weights.append({mapping['head']:1.0})
            if i:
                a=(i-1)*columns+j; b=i*columns+j
                faces.append((a,(i-1)*columns+(j+1)%columns,i*columns+(j+1)%columns,b))

    def ear_distance(p):
        if abs(p.x)<.060: return 1.0
        return ((p.y-.014)/.029)**2+((p.z-1.653)/.038)**2-1.0

    # Actual rounded ear openings in the inflated shell. Lowering all side hair
    # would expose too much skin; cutting only this contour keeps rear volume.
    new_vertices=[]; new_faces=[]; new_uvs=[]; used={}
    for face in faces:
        samples=[(vertices[i],uvs[i]) for i in face]; clipped=[]
        for previous,current in zip(samples[-1:]+samples[:-1],samples):
            dp=ear_distance(previous[0]); dc=ear_distance(current[0])
            if (dp>=0)!=(dc>=0):
                t=dp/(dp-dc)
                clipped.append((previous[0].lerp(current[0],t),tuple(a+(b-a)*t for a,b in zip(previous[1],current[1]))))
            if dc>=0: clipped.append(current)
        if len(clipped)<3: continue
        output=[]
        for p,uv in clipped:
            key=tuple(round(v,7) for v in p)
            if key not in used:
                used[key]=len(new_vertices); new_vertices.append(p); new_uvs.append(uv)
            output.append(used[key])
        new_faces.append(output)
    static=(new_vertices,new_faces,new_uvs,[{mapping['head']:1.0} for _ in new_vertices])

    def bezier(control,steps=21):
        out=[]
        for i in range(steps):
            t=i/(steps-1); s=1-t
            out.append(control[0]*s**3+control[1]*3*s*s*t+control[2]*3*s*t*t+control[3]*t**3)
        return out

    def joints(label,curve,segments,kind):
        sampled=[curve[round(i*(len(curve)-1)/segments)].copy() for i in range(segments+1)]
        bpy.context.view_layer.objects.active=rig; rig.select_set(True)
        bpy.ops.object.mode_set(mode='EDIT')
        names=[]
        for i,point in enumerate(sampled):
            name='Student_Hair_'+label+'_'+str(i)
            bone=rig.data.edit_bones.new(name); bone.head=point
            bone.tail=sampled[i+1] if i<segments else point+(point-sampled[i-1]).normalized()*.008
            bone.parent=rig.data.edit_bones[names[-1] if names else mapping['head']]
            names.append(name)
        bpy.ops.object.mode_set(mode='OBJECT'); rig.select_set(False)
        chains.append({'id':label,'bones':names,'kind':kind})
        return names

    def loft(curve,width,depth,target,bones=None):
        vertices,faces,uvs,weights=target
        start=len(vertices); sides=10
        for i,p in enumerate(curve):
            t=i/(len(curve)-1)
            tangent=(curve[min(i+1,len(curve)-1)]-curve[max(0,i-1)]).normalized()
            normal=Vector((p.x,p.y-center.y,max(0,p.z-center.z)*.25)).normalized()
            across=tangent.cross(normal).normalized()
            if across.length<.1: across=Vector((1,0,0))
            outward=across.cross(tangent).normalized()
            shape=(.62+.38*math.sin(min(1,t/.25)*math.pi*.5))*(1-.97*t**2.8)
            blend={mapping['head']:1.0}
            if bones:
                f=t*(len(bones)-1); low=min(len(bones)-2,int(f)); fraction=min(1,f-low)
                blend={bones[low]:1-fraction,bones[min(low+1,len(bones)-2)]:fraction}
                if low==len(bones)-2: blend={bones[low]:1.0}
                if f<.5:
                    blend={name:w*(.35+1.3*f) for name,w in blend.items()}
                    blend[mapping['head']]=max(0,.65-1.3*f)
            for j in range(sides):
                angle=j*math.tau/sides
                vertices.append(p+across*math.cos(angle)*width*shape+outward*math.sin(angle)*depth*shape)
                uvs.append((j/sides,t)); weights.append(blend.copy())
                if i:
                    a=start+(i-1)*sides+j; b=start+i*sides+j
                    faces.append((a,start+(i-1)*sides+(j+1)%sides,start+i*sides+(j+1)%sides,b))
        faces.append(tuple(start+j for j in reversed(range(sides))))
        faces.append(tuple(start+(len(curve)-1)*sides+j for j in range(sides)))

    # Soft overlapping fringe lobes: three stiffer spring groups protect eyes.
    fringe_chains=[]
    for k in range(3):
        x=(k-1)*.045
        curve=bezier([Vector((x*.6,-.036,1.794)),Vector((x,-.075,1.780)),Vector((x,-.100,1.730)),Vector((x,-.096,1.682))])
        curve=[fit_forehead(p) for p in curve]
        fringe_chains.append(joints('Fringe'+str(k),curve,2,'fringe'))
    for i in range(12):
        x=-.071+.142*i/11
        tip=1.682+.013*math.cos(i*.9)**2
        curve=bezier([Vector((x*.65,-.036,1.794-.007*abs(x)/.07)),Vector((x*.92,-.079,1.785)),Vector((x,-.105,1.733)),Vector((x*1.03,-.098,tip))])
        curve=[fit_forehead(p) for p in curve]
        loft(curve,.0095+.0015*math.sin(i)**2,.0038,moving,fringe_chains[min(2,i//4)])

    for sign in [-1,1]:
        main=bezier([Vector((sign*.074,-.034,1.765)),Vector((sign*.093,-.055,1.723)),Vector((sign*.087,-.060,1.648)),Vector((sign*.073,-.049,1.586))])
        bones=joints('Side'+str(sign),main,3,'side')
        for j in range(3):
            curve=[p+Vector((sign*j*.003,j*.002,-j*.007)) for p in main]
            loft(curve,.0085-j*.001,.005,moving,bones)

    # Gathered back volume follows the new shell, not the old source grooms.
    anchor=shell(2.42,.53)+Vector((.002,.002,.002))
    back_lobes=0
    for i in range(18):
        a=1.82+(math.tau-3.64)*i/17
        root=shell(a,.92)
        curve=[]
        for j in range(19):
            t=j/18
            q=root.lerp(anchor,t)+Vector((-.008*math.sin(t*math.pi),.014*math.sin(t*math.pi),.010*math.sin(t*math.pi)))
            d=q-center
            q=center+Vector((d.x/radii.x,d.y/radii.y,d.z/radii.z)).normalized()*1.0*radii
            curve.append(q+(q-center).normalized()*.002)
        if any(ear_distance(p)<.65 for p in curve): continue
        loft(curve,.006,.0018,static)
        back_lobes+=1

    for k in range(4):
        angle=math.tau*k/4
        spread=Vector((math.cos(angle)*.018,math.sin(angle)*.014,0))
        curve=bezier([anchor,anchor+Vector((.042,.032,-.065))+spread,anchor+Vector((.072,.054,-.235))+spread,anchor+Vector((.061+.009*math.sin(k),.038,-.355+.012*math.cos(k)))],29)
        bones=joints('Tail'+str(k),curve,4,'tail')
        loft(curve,.026+.003*math.cos(k),.018,moving,bones)

    for sign in [-1,1]:
        curve=bezier([Vector((sign*.058,.081,1.692)),Vector((sign*.075,.102,1.658)),Vector((sign*.079,.105,1.618)),Vector((sign*.071,.105,1.589))])
        bones=joints('Nape'+str(sign),curve,2,'nape')
        for j in range(4):
            loft([p+Vector((sign*j*.003,0,j*.002)) for p in curve],.0038,.0018,moving,bones)

    def mesh_object(name,data):
        vertices,faces,uvs,weights=data
        mesh=bpy.data.meshes.new(name); mesh.from_pydata(vertices,[],faces); mesh.update()
        uv=mesh.uv_layers.new(name='UVMap')
        for loop in mesh.loops: uv.data[loop.index].uv=uvs[loop.vertex_index]
        obj=bpy.data.objects.new(name,mesh); bpy.context.collection.objects.link(obj)
        material=bpy.data.materials.new('StudentHair_Volume_'+name); material.use_nodes=True; material.use_backface_culling=False
        material.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(.012,.009,.016,1)
        material.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value=.6
        mesh.materials.append(material)
        for polygon in mesh.polygons: polygon.use_smooth=True
        groups={n:obj.vertex_groups.new(name=n) for n in set(n for w in weights for n in w)}
        for i,blend in enumerate(weights):
            total=sum(blend.values())
            for n,w in blend.items():
                if w>0: groups[n].add([i],w/total,'REPLACE')
        obj.parent=rig; modifier=obj.modifiers.new('HumanoidSkin','ARMATURE'); modifier.object=rig
        return obj
    return mesh_object('NewGuideHair',static),mesh_object('NewLooseHair',moving),{'chains':chains,'static_lobes':back_lobes,'design':'fresh volume shell, forehead-fitted fringe and four-lobe side ponytail',
        'forehead_clearance_m':.008,'fringe_max_inset_m':max(fitted_samples,default=0)}
