"""Rest-space tailoring only; keeps the source UVs, body and humanoid rests."""
import bpy, bmesh


def smoothstep(a, b, value):
    t = max(0.0, min(1.0, (value-a)/(b-a)))
    return t*t*(3.0-2.0*t)


def fit_blouse(mesh):
    changed = 0
    largest = 0.0
    for vertex in mesh.vertices:
        x, y, z = vertex.co
        # A single continuous cloth panel replaces the two skin-tight cups.
        # Blend back into the original side seams, collar and waistband.
        blend = smoothstep(1.155, 1.185, z)*(1-smoothstep(1.375, 1.435, z))
        blend *= 1-smoothstep(.100, .155, abs(x))
        blend *= 1-smoothstep(-.065, -.025, y)
        if blend <= 0:
            continue
        target = -.115 + .028*(x/.13)**2 + .018*((z-1.30)/.15)**2
        move = (target-y)*blend
        vertex.co.y += move
        largest = max(largest, abs(move))
        changed += 1
    # Source garment panels share positions but may split normals at UV seams.
    # Welding coincident points retains per-loop UVs and removes the hard ridge.
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=.00015)
    # Cover the original open placket/panel cuts with an opaque cloth lining.
    # It follows the same drape just behind the outer shirt, not a skin surface.
    material = bpy.data.materials.new('StudentBlouseLining')
    material.use_nodes = True
    bsdf = material.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value = (.92, .91, .90, 1)
    bsdf.inputs['Roughness'].default_value = .88
    mesh.materials.append(material)
    uv = bm.loops.layers.uv.active
    grid = []
    for row in range(17):
        z = 1.175 + .205*row/16
        line = []
        for column in range(17):
            x = -.095 + .190*column/16
            y = -.115 + .028*(x/.13)**2 + .018*((z-1.30)/.15)**2 + .0015
            line.append(bm.verts.new((x, y, z)))
        grid.append(line)
    for row in range(16):
        for column in range(16):
            face = bm.faces.new((grid[row][column], grid[row][column+1], grid[row+1][column+1], grid[row+1][column]))
            face.material_index = len(mesh.materials)-1
            face.smooth = True
            if uv:
                for loop in face.loops: loop[uv].uv = (.5, .5)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    return {'front_vertices_fitted': changed, 'max_front_displacement_m': largest,
            'body_changed': False, 'opaque_lining_faces': 256,
            'fit': 'continuous woven blouse front with opaque inner lining'}
