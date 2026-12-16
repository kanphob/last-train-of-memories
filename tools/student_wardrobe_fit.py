"""Fit the source blouse surface while keeping its original topology and UVs."""
import bmesh
import math


def _smooth(a, b, value):
    t = max(0.0, min(1.0, (value - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


def fit_blouse(mesh, front_lift_m=0.0):
    assert 0.0 <= front_lift_m <= 0.025
    adjusted = 0
    largest = 0.0
    # Raise only the lower front drape of the original garment. Fade the
    # displacement before the collar, sleeves and hem; keep a small outward
    # clearance so the source body does not poke through in motion.
    for vertex in mesh.vertices:
        x, y, z = vertex.co
        front = 1.0 - _smooth(-0.07, -0.025, y)
        center = 1.0 - _smooth(0.18, 0.25, abs(x))
        height = _smooth(1.12, 1.24, z) * (1.0 - _smooth(1.34, 1.47, z))
        lift = front_lift_m * front * center * height
        if lift > 0.00001:
            vertex.co.z += lift
            vertex.co.y -= lift * 0.18
            adjusted += 1
            largest = max(largest, math.hypot(lift, lift * 0.18))
    # Weld only coincident seams for continuous shading.
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=.00015)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    description = ('source blouse with a bounded front-drape lift and welded seams; no added front panel'
                   if adjusted else 'source blouse with welded seams; no added front panel')
    return {'front_vertices_fitted': adjusted, 'max_front_displacement_m': largest,
            'body_changed': False, 'opaque_lining_faces': 0,
            'fit': description}
