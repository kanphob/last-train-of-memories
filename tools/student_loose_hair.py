"""Layered, scalp-attached loose locks for the independent student hairstyle."""
import bpy, math
from mathutils import Vector

def create_loose_hair(scalp, tail_centers, rig, mapping, bind):
    points=[]; faces=[]; uvs=[]
    groups={'nape':0,'rear_sweep':0,'crown':0,'tail':0}

    def ribbon(curve,normals,width):
        start=len(points); steps=len(curve)
        for i,(center,normal) in enumerate(zip(curve,normals)):
            t=i/(steps-1)
            tangent=(curve[min(i+1,steps-1)]-curve[max(0,i-1)]).normalized()
            across=tangent.cross(normal).normalized()
            if across.length<.1: across=Vector((1,0,0))
            normal=across.cross(tangent).normalized()
            taper=(.65+.35*math.sin(min(1.0,t/.25)*math.pi*.5))*(1.0-.985*t**1.7)
            for column in range(5):
                u=column/4; x=u*2-1
                points.append(center+across*(x*width*taper)+normal*((1-x*x)*width*.13*taper))
                uvs.append((u,t))
                if i and column:
                    a=start+(i-1)*5+column-1; b=start+i*5+column-1
                    faces.append((a,b,b+1,a+1))

    # Two staggered rows around the rear/side rim, with soft outward tips.
    # Roots start on actual scalp. The arc stays behind the ear openings.
    for layer,number in [(0,24),(1,16)]:
        for j in range(number):
            phase=j*2.39996+layer*.8
            angle=-1.20+2.40*(j+.5)/number
            query=Vector((.073*math.sin(angle),.020+.090*math.cos(angle),1.650+layer*.052+.025*abs(math.sin(angle))))
            root,normal,_,_=scalp.find_nearest(query)
            normal=Vector((normal.x,normal.y,max(0.0,normal.z)*.2)).normalized()
            lateral=Vector((math.cos(angle),-math.sin(angle),0))
            length=(.035+.018*(.5+.5*math.sin(phase)))*(1.0 if layer==0 else 1.10)
            curve=[]; normals=[]
            for i in range(15):
                t=i/14
                bend=.007*math.sin(t*math.pi*.70)**2
                center=root+normal*(.0008+bend)+lateral*(.007*math.sin(t*math.pi*.8+phase)*t**1.6)
                center.z-=length*t-.004*math.sin(t*math.pi)*t
                center.y=max(center.y,.047)
                curve.append(center); normals.append(normal)
            ribbon(curve,normals,.0016+.0009*(.5+.5*math.cos(phase)))
            groups['nape']+=1

    # Shallow fan-shaped clumps add flow to the smooth back cap, with mixed tips.
    for j in range(20):
        angle=-1.20+2.40*(j+.5)/20
        root_query=Vector((.066*math.sin(angle),.035+.070*math.cos(angle),1.633+.060*abs(math.sin(angle))))
        tip_query=Vector((.059+.004*math.sin(j*1.8),.083+.004*math.cos(j),1.730+.006*math.sin(j*1.4)))
        curve=[]; normals=[]
        for i in range(17):
            t=i/16
            query=root_query.lerp(tip_query,t)+Vector((-.009*math.sin(t*math.pi),.012*math.sin(t*math.pi),.006*math.sin(t*math.pi)))
            position,normal,_,_=scalp.find_nearest(query)
            center=position+normal*(.0008+.0015*math.sin(t*math.pi))
            curve.append(center); normals.append(normal)
        ribbon(curve,normals,.0017+.0009*math.sin(j*1.4)**2)
        groups['rear_sweep']+=1

    # Small attached wisps, not tall spikes, soften the crown silhouette.
    for j in range(8):
        angle=math.tau*j/8
        start=Vector((.042*math.sin(angle),.025+.040*math.cos(angle),1.773))
        end=start+Vector((.021*math.cos(angle+.4),.021*math.sin(angle+.4),-.009))
        curve=[]; normals=[]
        for i in range(13):
            t=i/12
            position,normal,_,_=scalp.find_nearest(start.lerp(end,t))
            curve.append(position+normal*(.0006+.006*math.sin(t*math.pi)))
            normals.append(normal)
        ribbon(curve,normals,.0010)
        groups['crown']+=1

    # A dozen slender outer locks break up the ponytail's uniform tube surface.
    for j in range(12):
        angle=math.tau*j/12
        first=2; last=len(tail_centers)-1-(j%3)
        curve=[]; normals=[]
        for i in range(first,last+1):
            t=i/(len(tail_centers)-1)
            u=(i-first)/(last-first)
            tangent=(tail_centers[min(i+1,len(tail_centers)-1)]-tail_centers[max(0,i-1)]).normalized()
            axis=tangent.cross(Vector((0,1,0))).normalized()
            depth=tangent.cross(axis).normalized()
            normal=(axis*math.cos(angle)+depth*math.sin(angle)*.78).normalized()
            radius=(.010+.020*math.sin(min(1.0,t/.38)*math.pi*.5))*(1.0-.94*t**1.4)
            offset=(axis*math.cos(angle)+depth*math.sin(angle)*.78)*radius
            center=tail_centers[i]+offset+normal*(.0004+.004*u*u)
            curve.append(center); normals.append(normal)
        ribbon(curve,normals,.0022)
        groups['tail']+=1

    mesh=bpy.data.meshes.new('StudentLooseHair'); mesh.from_pydata(points,[],faces); mesh.update()
    uv=mesh.uv_layers.new(name='UVMap')
    for loop in mesh.loops: uv.data[loop.index].uv=uvs[loop.vertex_index]
    obj=bpy.data.objects.new('NewLooseHair',mesh); bpy.context.collection.objects.link(obj)
    material=bpy.data.materials.new('StudentHair_Black_Loose'); material.use_nodes=True
    material.diffuse_color=(.012,.009,.016,1); material.use_backface_culling=False
    bsdf=material.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value=material.diffuse_color
    bsdf.inputs['Roughness'].default_value=.68
    mesh.materials.append(material)
    for polygon in mesh.polygons: polygon.use_smooth=True
    bind(obj,rig,mapping,lambda _: {'head':1.0})
    return obj,groups
