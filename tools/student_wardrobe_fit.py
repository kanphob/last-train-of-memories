"""Clean source garment seams without adding or reshaping a front panel."""
import bmesh


def fit_blouse(mesh):
    # Preserve garment positions/UVs; only join coincident seams for normals.
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=.00015)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    return {'front_vertices_fitted': 0, 'max_front_displacement_m': 0.0,
            'body_changed': False, 'opaque_lining_faces': 0,
            'fit': 'source blouse with welded seams; no added front panel'}
